-- PotionService.luau (ServerScriptService.Server.Services.PotionService)
-- Purpose: boost potions (Sean 2026-12-08, Ace OK): the potion bag (saved `potions`), drinking one (RequestDrinkPotion), the
-- boost timers (saved `boosts` = seconds left; they only run while you're online), and the two numbers other services ask:
-- CashFraction (InventoryService.CompleteSale adds it like the friend boost) and XpMult (EconomyService.AddXp).
-- Potions are earned (PlaytimeService gives them through Give) and, since 2026-12-08 (Ace OK, docs/05 K), also sold as developer
-- products (MonetizationService gives them through Give with `paid` = true: past the bag limit). The Longer Potions pass
-- (Config.Monetization potionTimeMult) makes every drink last longer and raises the boost cap by the same factor.
-- While a boost runs the Player attribute DF_Boost<Money|Xp>Ends = the os.time() it ends, so the HUD can count down.
-- Owner: Dev 3 (Sean). Depends on: DataService (GetValue, Set, OnPlayerLoaded, OnPlayerReleasing), Config.Potions,
-- Shared.PlaytimeRules (stack), Shared.Remotes (RequestDrinkPotion, Notify), Lib.RemoteGuard, Lib.Log.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Potions = require(ReplicatedStorage.Shared.Config.Potions)
local PlaytimeRules = require(ReplicatedStorage.Shared.PlaytimeRules)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)

local PotionService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("PotionService", DEBUG)

local DataService = nil
local MonetizationService = nil -- optional (tests run without it): the Longer Potions pass
-- [player] = { [boostId] = os.time() the boost ends (0 = off) }. Built from the saved seconds left when the player loads, so
-- the time you were away doesn't count.
local ends: { [any]: { [string]: number } } = {}

local LONGER_MULT = (Monetization.BY_PASS.LongerPotions and Monetization.BY_PASS.LongerPotions.potionTimeMult) or 1

-- The Longer Potions pass: how much longer each drink lasts (1 without it). The boost cap grows by the same factor.
local function timeMult(player: any): number
	if MonetizationService and MonetizationService.Has(player, "LongerPotions") then
		return LONGER_MULT
	end
	return 1
end

-- The most seconds a boost can hold for this player (60 min, or 120 min with Longer Potions).
function PotionService.MaxSeconds(player: any): number
	return Potions.MaxBoostSeconds * timeMult(player)
end

local function isInstance(player: any): boolean
	return typeof(player) == "Instance"
end

local function notify(player: any, kind: string, text: string)
	if isInstance(player) and player:IsA("Player") then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

local function setAttributes(player: any, now: number)
	if not isInstance(player) then
		return
	end
	local mine = ends[player]
	for _, boostId in Potions.BOOST_ORDER do
		local at = mine and mine[boostId] or 0
		player:SetAttribute("DF_Boost" .. boostId .. "Ends", if at > now then at else nil)
	end
end

-- The player's timers, loaded from the save the first time we need them (`now` = when they joined).
local function timers(player: any, now: number): { [string]: number }?
	local mine = ends[player]
	if mine then
		return mine
	end
	local saved = DataService.GetValue(player, "boosts")
	if type(saved) ~= "table" then
		return nil
	end
	mine = {}
	for _, boostId in Potions.BOOST_ORDER do
		local left = tonumber(saved[boostId]) or 0
		left = math.clamp(math.floor(left), 0, Potions.MaxBoostSeconds * LONGER_MULT) -- never cut a Longer Potions boost on load
		mine[boostId] = if left > 0 then now + left else 0
	end
	ends[player] = mine
	return mine
end

-- Seconds left on a boost (0 = not running).
function PotionService.SecondsLeft(player: any, boostId: string, now: number?): number
	local t = now or os.time()
	local mine = ends[player]
	local at = mine and mine[boostId] or 0
	return math.max(0, at - t)
end

-- Extra cash as a fraction of a sale's price (0.5 while a Money boost runs, else 0).
function PotionService.CashFraction(player: any, now: number?): number
	if PotionService.SecondsLeft(player, "Money", now) > 0 then
		return Potions.Boosts.Money.cashBonus
	end
	return 0
end

-- XP multiplier (2 while an XP boost runs, else 1).
function PotionService.XpMult(player: any, now: number?): number
	if PotionService.SecondsLeft(player, "Xp", now) > 0 then
		return Potions.Boosts.Xp.xpMult
	end
	return 1
end

local function saveTimers(player: any, now: number): boolean
	local mine = ends[player]
	if mine == nil then
		return true
	end
	local left = {}
	for _, boostId in Potions.BOOST_ORDER do
		left[boostId] = math.max(0, (mine[boostId] or 0) - now)
	end
	return DataService.Set(player, "boosts", left)
end

-- Puts `count` potions of `kind` in the bag. Works inside DataService.CommitReward (PlaytimeService, MonetizationService).
-- `paid` = true (a Robux purchase): the bag limit is ignored, a bought potion is never refused. Returns ok, reason
-- ("unknown" | "notLoaded" | "bagFull" | "saveFailed").
function PotionService.Give(player: any, kind: string, count: number?, paid: boolean?): (boolean, string?)
	local n = count or 1
	if type(kind) ~= "string" or Potions.Kinds[kind] == nil or type(n) ~= "number" or n < 1 or n % 1 ~= 0 then
		return false, "unknown"
	end
	local held = DataService.GetValue(player, "potions." .. kind)
	if type(held) ~= "number" then
		return false, "notLoaded"
	end
	if paid ~= true and held + n > Potions.MaxHeld then
		return false, "bagFull"
	end
	if not DataService.Set(player, "potions." .. kind, held + n) then
		return false, "saveFailed"
	end
	return true, nil
end

-- Drinks one potion of `kind`: its boosts get its seconds added (capped). Returns ok, reason
-- ("unknown" | "notLoaded" | "noPotion" | "full" | "saveFailed").
function PotionService.Drink(player: any, kind: any, now: number?): (boolean, string?)
	local t = now or os.time()
	if type(kind) ~= "string" or Potions.Kinds[kind] == nil then
		return false, "unknown"
	end
	local potion = Potions.Kinds[kind]
	local held = DataService.GetValue(player, "potions." .. kind)
	local mine = timers(player, t)
	if type(held) ~= "number" or mine == nil then
		return false, "notLoaded"
	end
	if held < 1 then
		return false, "noPotion"
	end
	-- don't waste a potion: refuse if every boost it gives is already at the cap
	local cap = PotionService.MaxSeconds(player)
	local anyRoom = false
	for _, boostId in potion.boosts do
		if PotionService.SecondsLeft(player, boostId, t) < cap then
			anyRoom = true
		end
	end
	if not anyRoom then
		return false, "full"
	end
	if not DataService.Set(player, "potions." .. kind, held - 1) then
		return false, "saveFailed"
	end
	for _, boostId in potion.boosts do
		local left = PlaytimeRules.stack(PotionService.SecondsLeft(player, boostId, t), potion.seconds * timeMult(player), cap)
		mine[boostId] = t + left
	end
	saveTimers(player, t)
	setAttributes(player, t)
	log.info(`{if isInstance(player) then player.Name else tostring(player)} drank a {kind} potion`)
	return true, nil
end

-- Forget a player's timers (after saving them). Also used by tests.
function PotionService.Unload(player: any, now: number?)
	local t = now or os.time()
	saveTimers(player, t)
	ends[player] = nil
end

function PotionService.Init(services)
	DataService = services.DataService
	MonetizationService = services.MonetizationService
	log.info("Init")
end

function PotionService.Start()
	DataService.OnPlayerLoaded(function(player)
		local t = os.time()
		timers(player, t)
		setAttributes(player, t)
	end)
	DataService.OnPlayerReleasing(function(player)
		PotionService.Unload(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		ends[player] = nil -- normally already gone (OnPlayerReleasing); never keep a left player in memory
	end)

	Remotes.RequestDrinkPotion.OnServerEvent:Connect(function(player, kind, ...)
		local valid = select("#", ...) == 0 and type(kind) == "string" and #kind <= 20
		if not RemoteGuard.allow(player, "RequestDrinkPotion", 3, valid) then
			return
		end
		local ok, reason = PotionService.Drink(player, kind)
		local potion = Potions.Kinds[kind]
		if ok and potion then
			notify(player, "Good", `{potion.icon} {potion.name}! {potion.text}.`)
		elseif reason == "noPotion" then
			notify(player, "Info", "You don't have that potion. Earn potions from Playtime rewards!")
		elseif reason == "full" then
			notify(player, "Info", `That boost is already at the {PotionService.MaxSeconds(player) // 60} minute limit. Drink it later!`)
		elseif reason ~= "notLoaded" then
			notify(player, "Info", "Couldn't drink the potion right now. Please try again.")
			log.warn(player.Name, "drink refused:", tostring(reason))
		end
	end)

	-- save the timers now and then (a server crash loses at most this much), and clear ended boosts
	task.spawn(function()
		while true do
			task.wait(Potions.SaveEverySeconds)
			local t = os.time()
			for player, mine in ends do
				if isInstance(player) and player.Parent ~= nil then
					local running = false
					for _, at in mine do
						if at > 0 then
							running = true
						end
					end
					if running then
						saveTimers(player, t)
						for boostId, at in mine do
							if at > 0 and at <= t then
								mine[boostId] = 0 -- ended: saved as 0 above
							end
						end
						setAttributes(player, t)
					end
				end
			end
		end
	end)
	log.info("Start")
end

return PotionService
