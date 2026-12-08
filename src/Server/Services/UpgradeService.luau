-- UpgradeService.luau
-- Purpose: buys shop upgrades (tools, shelves, storage, sign, decor, expansions) through RequestBuyUpgrade.
-- Owner: Dev 1 (Ace). Depends on: DataService, EconomyService, PlotService, Shared.Config.Upgrades.
-- Validation order (docs/STATUS.md "Implementation requirements"): id -> next level exists -> player level ->
-- `requires` owned -> afford. Expansion MODELS (Back Room / Showroom from ServerStorage) are not cloned here yet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization) -- cashPrice: the VIP cash discount
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local DecorStock = require(ReplicatedStorage.Shared.DecorStock)
local DecorRooms = require(ReplicatedStorage.Shared.Config.DecorRooms)
local Hours = require(ReplicatedStorage.Shared.Hours)
local CollectionService = game:GetService("CollectionService")


-- Decor is bought at its room's counter in the Warehouse Market (parts tagged DecorStall, attribute Room), while the market is open.
local function isNearDecorStall(player: Player, room: any): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	for _, part in CollectionService:GetTagged(DecorRooms.TAG) do
		if part:IsA("BasePart") and part:GetAttribute("Room") == room and (part.Position - root.Position).Magnitude <= DecorRooms.BuyMaxStuds then
			return true
		end
	end
	return false
end
local UpgradeService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("UpgradeService", DEBUG)

local DataService, EconomyService, PlotService, CollectionBookService = nil, nil, nil, nil

local function notify(player: any, kind: string, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

-- Returns ok, reason ("unknown", "closed", "outOfStock", "maxed", "level", "requires", "cash", "saveFailed"), newLevel.
function UpgradeService.BuyUpgrade(player: Player, upgradeId: string): (boolean, string?, number?)
	-- 1. exists in Config
	if not Validate.isConfigId(upgradeId, Upgrades) then
		return false, "unknown", nil
	end
	local def = Upgrades[upgradeId]
	-- 1b. its tab is switched off (Economy.ClosedUpgradeTabs: decor waits for the decor shop); the client hides it,
	-- but a hand-made request must be refused here too
	if (Economy.ClosedUpgradeTabs or {})[def.tab] then
		return false, "closed", nil
	end
	-- 1b2. the decor shop is closed (DecorRooms.SHOP_OPEN = false): no new decor, bought decor stays in the shop
	if def.tab == DecorRooms.TAB and DecorRooms.SHOP_OPEN == false then
		return false, "closed", nil
	end
	-- 1c. one upgrade switched off (comingSoon = true: the Showroom and Upper Back Room wait for the decor shop)
	if def.comingSoon then
		return false, "closed", nil
	end
	-- 1d. a decor piece is only sold while it is in the decor stock (the nicer the piece, the rarer: Shared/DecorStock)
	if DecorStock.isStocked(def) and not DecorStock.inStock(DecorStock.restockIndex(os.time()), upgradeId) then
		return false, "outOfStock", nil
	end
	local data = DataService.Get(player)
	if data == nil then
		return false, "noData", nil
	end

	-- 2. the next level exists
	local owned = data.upgrades[upgradeId] or 0
	local nextLevel = owned + 1
	if nextLevel > def.maxLevel then
		return false, "maxed", nil
	end

	-- 3. player level
	if data.level < def.requiredLevel[nextLevel] then
		return false, "level", nil
	end

	-- 4. `requires`: requiredLevel alone is not enough (all decor is level 1)
	if def.requires and (data.upgrades[def.requires] or 0) < 1 then
		return false, "requires", nil
	end
	-- 4b. `levelRequires`: one level needs another upgrade (Display Shelves 4-5 stand upstairs, in the Showroom)
	local levelNeeds = def.levelRequires and def.levelRequires[nextLevel]
	if levelNeeds and (data.upgrades[levelNeeds] or 0) < 1 then
		return false, "requires", nil
	end

	-- 5. afford + pay (Spend checks again and can't be raced), then save the new level; refund if saving fails
	local cost = Monetization.cashPrice(def.costs[nextLevel], data.entitlements) -- VIP pays 10% less
	if not EconomyService.Spend(player, cost, "Shop", upgradeId) then
		return false, "cash", nil
	end
	if not DataService.Set(player, "upgrades." .. upgradeId, nextLevel) then
		EconomyService.AddCash(player, cost, "Refund")
		return false, "saveFailed", nil
	end
	Analytics.Step(player, Analytics.STEP.BoughtUpgrade)

	PlotService.RefreshSlots(player) -- shelves / showroom change which slots are enabled
	CollectionBookService.RefreshRating(player)
	notify(player, "Upgrade", `{def.name} level {nextLevel}`)
	log.info(`bought {upgradeId} level {nextLevel} for ${cost}`)
	return true, nil, nextLevel
end

function UpgradeService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	PlotService = services.PlotService
	CollectionBookService = services.CollectionBookService
	log.info("Init")
end

-- An upgrade taken out of the game (Economy.RemovedUpgradeRefunds) is paid back once: every level the player owned, then the
-- saved level is cleared so it can never be paid twice. Runs on join. Returns the amount refunded.
function UpgradeService.RefundRemovedUpgrades(player: Player): number
	local owned = DataService.GetValue(player, "upgrades")
	if type(owned) ~= "table" then
		return 0
	end
	local total = 0
	for upgradeId, removed in Economy.RemovedUpgradeRefunds or {} do
		local level = owned[upgradeId]
		if type(level) == "number" and level > 0 and Upgrades[upgradeId] == nil then
			local refund = 0
			for i = 1, math.min(level, #removed.costs) do
				refund += removed.costs[i]
			end
			-- clear first: if saving fails, nothing is paid (no double refund on the next join)
			if DataService.Set(player, "upgrades." .. upgradeId, nil) then
				EconomyService.AddCash(player, refund, "Refund")
				total += refund
				log.info(`refunded removed upgrade {upgradeId} level {level}: ${refund}`)
				notify(player, "Info", `The {removed.name or upgradeId} was removed from the game: you got your ${refund} back.`)
			end
		end
	end
	return total
end

function UpgradeService.Start()
	DataService.OnPlayerLoaded(function(player)
		UpgradeService.RefundRemovedUpgrades(player)
	end)
	Remotes.RequestBuyUpgrade.OnServerEvent:Connect(function(player, upgradeId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(upgradeId, 96) and Upgrades[upgradeId] ~= nil
		if not RemoteGuard.allow(player, "RequestBuyUpgrade", 3, valid) then
			return
		end
		-- decor is only sold at its room's counter in the market (and only while the market is open): the Decor tab is not in the normal window
		local def = Upgrades[upgradeId]
		if def and def.tab == DecorRooms.TAB then
			if DecorRooms.SHOP_OPEN == false then
				Remotes.Notify:FireClient(player, "Info", "The decor shop is coming soon!")
				return
			end
			if not Hours.marketOpenFor(player) then
				Remotes.Notify:FireClient(player, "Problem", "The Warehouse Market is closed. It opens at " .. Hours.format(Hours.MARKET_OPEN) .. ".")
				return
			end
			if not isNearDecorStall(player, def.room) then
				Remotes.Notify:FireClient(player, "Info", "Buy decor at its room's counter in the Warehouse Market, upstairs.")
				return
			end
		end
		local _, reason = UpgradeService.BuyUpgrade(player, upgradeId)
		if reason == "outOfStock" then
			Remotes.Notify:FireClient(player, "Problem", "That decor is out of stock right now. New stock arrives every few minutes.")
		end
	end)

	-- Unequip / reequip a decor piece the player owns (RequestUnequipDecor): it stays bought (the rating keeps counting
	-- it), only the models in the shop are hidden (PlotService.applyDecor reads decorHidden). It's the player's own shop,
	-- so it works from anywhere — no cash and no stall check needed.
	Remotes.RequestUnequipDecor.OnServerEvent:Connect(function(player, upgradeId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(upgradeId, 96) and Upgrades[upgradeId] ~= nil
		if not RemoteGuard.allow(player, "RequestUnequipDecor", 5, valid) then
			return
		end
		local def = Upgrades[upgradeId]
		local data = DataService.Get(player)
		if def == nil or def.decorSlots == nil or data == nil or (data.upgrades[upgradeId] or 0) < 1 then
			return -- only a decor piece the player already owns
		end
		local nowHidden = (data.decorHidden or {})[upgradeId] ~= true
		if not DataService.Set(player, "decorHidden." .. upgradeId, if nowHidden then true else nil) then
			return
		end
		PlotService.RefreshSlots(player)
		notify(player, "Upgrade", if nowHidden then `{def.name} stored away` else `{def.name} back in the shop`)
		log.info(`unequip toggle {upgradeId} -> {if nowHidden then "hidden" else "shown"}`)
	end)
	log.info("Start")
end

return UpgradeService
