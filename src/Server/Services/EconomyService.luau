-- EconomyService.luau
-- Purpose: the ONLY place cash and XP change: add cash, spend cash, add XP (with level-ups and their cash reward).
-- Owner: Dev 1 (Ace). Depends on: DataService, Shared.Config.Economy, Shared.Formulas.
-- `xp` in the saved data is progress INSIDE the current level (it resets to 0 on level-up), see docs/02 §7.
-- All amounts must be whole numbers >= 0; anything else is refused, so a bug elsewhere can't mint or steal money.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local EconomyService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("EconomyService", DEBUG)

local DataService = nil
local PotionService = nil -- optional (tests run without it): the XP Potion boost (Sean 2026-12-08, Ace OK)
local MonetizationService = nil -- optional (tests run without it): the 2x XP pass (Sean 2026-12-08, Ace OK)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)

-- Players can leave mid-action, so only fire to real, present players.
local function notify(player: any, kind: string, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

function EconomyService.GetCash(player: Player): number?
	return DataService.GetValue(player, "cash")
end

function EconomyService.GetLevel(player: Player): number?
	return DataService.GetValue(player, "level")
end

function EconomyService.CanAfford(player: Player, amount: number): boolean
	local cash = DataService.GetValue(player, "cash")
	return Validate.isInteger(amount, 0) and type(cash) == "number" and cash >= amount
end

-- reason "Sale" also counts towards stats.earned. Returns true if the cash was added.
function EconomyService.AddCash(player: Player, amount: number, reason: string?): boolean
	if not Validate.isInteger(amount, 0) then
		log.warn("AddCash refused: bad amount", tostring(amount))
		return false
	end
	local cash = DataService.GetValue(player, "cash")
	if type(cash) ~= "number" then
		return false
	end
	if not DataService.Set(player, "cash", cash + amount) then
		return false
	end
	if reason == "Sale" and amount > 0 then
		local earned = DataService.GetValue(player, "stats.earned") or 0
		DataService.Set(player, "stats.earned", earned + amount)
	end
	if DataService.IsPreparingReward and DataService.IsPreparingReward(player) then
		DataService.AfterRewardCommit(player, function() Analytics.CashIn(player, amount, cash + amount, reason) end)
	else
		Analytics.CashIn(player, amount, cash + amount, reason)
	end
	return true
end

-- Receives only server-priced inventory sales or disposals. Analytics follow a successful profile commit.
function EconomyService.CreditItemPayout(player: Player, expected: { [string]: any }, amount: number, sale: boolean): boolean
	local cash = DataService.CommitItemPayout(player, expected, amount, sale)
	if cash == nil then
		return false
	end
	Analytics.CashIn(player, amount, cash, if sale then "Sale" else "Dispose")
	return true
end

-- Takes the cash only if the player has enough. No yielding between the check and the write, so it can't double-spend.
-- reason / sku (optional) only label the analytics event ("Shop", the crate / skin / upgrade id); they change nothing else.
function EconomyService.Spend(player: Player, amount: number, reason: string?, sku: string?): boolean
	if not Validate.isInteger(amount, 0) then
		log.warn("Spend refused: bad amount", tostring(amount))
		return false
	end
	local cash = DataService.GetValue(player, "cash")
	if type(cash) ~= "number" or cash < amount then
		return false
	end
	local ok = DataService.Set(player, "cash", cash - amount)
	if ok then
		Analytics.CashOut(player, amount, cash - amount, reason, sku)
	end
	return ok
end

-- Adds XP, levels up as often as needed (up to Economy.MaxLevel) and pays $50 x new level for each level.
-- Returns ok, levelsGained.
-- noBoost = true: exactly `amount` (admin / DevTools). Otherwise boosts ADD up: XP Potion +1x (PotionService.XpMult) and the
-- 2x XP pass +1x (Config.Monetization DoubleXp.xpBonus), so both together = 3x, never 4x.
function EconomyService.AddXp(player: Player, amount: number, noBoost: boolean?): (boolean, number)
	if not Validate.isInteger(amount, 0) then
		log.warn("AddXp refused: bad amount", tostring(amount))
		return false, 0
	end
	if noBoost ~= true then
		local mult = 1
		if PotionService then
			mult += PotionService.XpMult(player) - 1
		end
		if MonetizationService and MonetizationService.Has(player, "DoubleXp") then
			mult += Monetization.BY_PASS.DoubleXp.xpBonus or 0
		end
		if mult > 1 then
			amount = math.floor(amount * mult + 0.5)
		end
	end
	local level = DataService.GetValue(player, "level")
	local xp = DataService.GetValue(player, "xp")
	if type(level) ~= "number" or type(xp) ~= "number" then
		return false, 0
	end

	local gained = 0
	if level >= Economy.MaxLevel then
		xp = 0 -- at the cap there is nothing to progress towards
	else
		xp += amount
		while level < Economy.MaxLevel do
			local needed = Formulas.xpToNext(level)
			if xp < needed then
				break
			end
			xp -= needed
			level += 1
			gained += 1
		end
		if level >= Economy.MaxLevel then
			xp = 0
		end
	end

	local preparing = DataService.IsPreparingReward and DataService.IsPreparingReward(player)
	if preparing and not DataService.Set(player, "xp", xp) then return false, 0 end
	if not preparing then DataService.Set(player, "xp", xp) end
	if gained > 0 then
		if preparing then
			if not DataService.Set(player, "level", level) then return false, 0 end
			for newLevel = level - gained + 1, level do
				if not EconomyService.AddCash(player, Economy.LevelUpRewardPerLevel * newLevel, "LevelUp") then return false, 0 end
			end
			DataService.AfterRewardCommit(player, function()
				if typeof(player) == "Instance" then player:SetAttribute("DF_Level", level) end
				notify(player, "LevelUp", "Level " .. level .. "!")
				log.info("level up -> " .. level)
			end)
			return true, gained
		end
		DataService.Set(player, "level", level)
		if typeof(player) == "Instance" then
			player:SetAttribute("DF_Level", level) -- the player list shows everyone's shop level
		end
		local previous = level - gained
		for newLevel = previous + 1, level do
			EconomyService.AddCash(player, Economy.LevelUpRewardPerLevel * newLevel, "LevelUp")
		end
		notify(player, "LevelUp", `Level {level}!`)
		log.info(`level up -> {level}`)
	end
	return true, gained
end

function EconomyService.Init(services)
	DataService = services.DataService
	PotionService = services.PotionService
	MonetizationService = services.MonetizationService
	log.info("Init")
end

function EconomyService.Start()
	-- publish the shop level as a player attribute once the save has loaded (the player list reads it; not saved data)
	if DataService.OnPlayerLoaded then
		DataService.OnPlayerLoaded(function(player)
			Analytics.Step(player, Analytics.STEP.Joined)
			local level = DataService.GetValue(player, "level")
			if typeof(player) == "Instance" and type(level) == "number" then
				player:SetAttribute("DF_Level", level)
			end
		end)
	end
	log.info("Start (no remotes: other services call this one)")
end

return EconomyService
