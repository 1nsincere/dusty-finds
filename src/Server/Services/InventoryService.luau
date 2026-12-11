-- InventoryService.luau
-- Purpose: owns the player's items: add, remove, update, capacity, waiting-box count, and Quick Sell (docs/01 B4, B10).
-- Owner: Dev 1 (Ace). Depends on: DataService, EconomyService, PlotService, Shared.Config (Items, Economy, Upgrades).
-- Other services change items ONLY through this module, so every item always has valid fields.
-- Unopened, Displayed and Exhibited items do not count towards capacity (docs/01 B4).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations) -- item.mutation: sale price multiplier

local InventoryService = {}
local StolenItems = require(script.Parent.Parent.Lib.StolenItems) -- WP8: a stolen item cannot be sold
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("InventoryService", DEBUG)

local VALID_STATES = { Unopened = true, Dirty = true, InProgress = true, Restored = true, Displayed = true, Exhibited = true }
local NOT_COUNTED = { Unopened = true, Displayed = true, Exhibited = true }

local DataService, EconomyService, PlotService, CollectionBookService = nil, nil, nil, nil
local DisplayService = nil -- optional: tests may run without it
local FriendBoostService = nil -- optional: tests may run without it (no boost then)
local PotionService = nil -- optional: tests may run without it (no Money Potion boost then)
local StaffService = nil -- optional: a hired Merchandiser adds a small share to SalePrice (docs/17)
local MonetizationService = nil -- optional: tests may run without it (no 2x Cash pass bonus then)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
local GroupReward = require(ReplicatedStorage.Shared.Config.GroupReward) -- the group members' sale bonus

-- uids come from HttpService:GenerateGUID. Only letters, digits and dashes are allowed, because a "." would
-- change the DataService path ("inventory.<uid>.state").
local function isUid(uid: any): boolean
	return type(uid) == "string" and #uid > 0 and #uid <= 64 and string.match(uid, "^[%w%-]+$") ~= nil
end

local function itemPath(uid: string): string
	return "inventory." .. uid
end

function InventoryService.GetCapacity(player: Player): number
	local upgrades = DataService.GetValue(player, "upgrades") or {}
	return Formulas.inventoryCapacity(upgrades.StorageRacks or 0, DataService.GetValue(player, "entitlements")) -- + the Big Storage pass
end

-- Number of items that use up capacity.
function InventoryService.CountUsed(player: Player): number
	local inventory = DataService.GetValue(player, "inventory") or {}
	local used = 0
	for _, item in inventory do
		if not NOT_COUNTED[item.state] then
			used += 1
		end
	end
	return used
end

function InventoryService.HasRoom(player: Player): boolean
	return InventoryService.CountUsed(player) < InventoryService.GetCapacity(player)
end

-- A copy of one item, or nil.
function InventoryService.Get(player: Player, uid: string)
	if not isUid(uid) then
		return nil
	end
	return DataService.GetValue(player, itemPath(uid))
end

-- Waiting boxes = distinct boxIds among Unopened items; `freeWaiting` = how many of those are Free Delivery boxes.
function InventoryService.CountWaitingBoxes(player: Player): (number, number)
	local inventory = DataService.GetValue(player, "inventory") or {}
	local seen: { [string]: boolean } = {}
	local boxes, freeWaiting = 0, 0
	for uid, item in inventory do
		if item.state == "Unopened" then
			local boxId = item.boxId or uid -- an item without a box counts as its own box
			if not seen[boxId] then
				seen[boxId] = true
				boxes += 1
				if item.crateId == "FreeDelivery" then
					freeWaiting += 1
				end
			end
		end
	end
	return boxes, freeWaiting
end

-- Creates an item. opts: golden, state (default "Unopened"), crateId, boxId. Returns uid, or nil plus a reason.
-- Unopened items skip the capacity check (it is checked when the box is opened).
function InventoryService.Add(player: Player, itemId: string, opts: { [string]: any }?): (string?, string?)
	opts = opts or {}
	if not Validate.isConfigId(itemId, Items) then
		return nil, "unknownItem"
	end
	local state = opts.state or "Unopened"
	if not VALID_STATES[state] then
		return nil, "badState"
	end
	if not NOT_COUNTED[state] and not InventoryService.HasRoom(player) then
		return nil, "full"
	end

	local uid = HttpService:GenerateGUID(false)
	local item = {
		uid = uid,
		itemId = itemId,
		golden = opts.golden == true,
		state = state,
		stepIndex = 1,
		stepScores = {},
		acquiredAt = os.time(),
		crateId = if type(opts.crateId) == "string" then opts.crateId else nil,
		boxId = if type(opts.boxId) == "string" then opts.boxId else nil,
	}
	if not DataService.Set(player, itemPath(uid), item) then
		return nil, "saveFailed"
	end
	return uid, nil
end

function InventoryService.Remove(player: Player, uid: string): boolean
	if not isUid(uid) or InventoryService.Get(player, uid) == nil then
		return false
	end
	return DataService.Set(player, itemPath(uid), nil)
end

local function validField(name: string, value: any): boolean
	if name == "state" then
		return type(value) == "string" and VALID_STATES[value] == true
	elseif name == "stepIndex" then
		return Validate.isInteger(value, 1, 20)
	elseif name == "stepScores" then
		if type(value) ~= "table" or #value > 20 then
			return false
		end
		for _, score in value do
			if not Validate.isNumber(score, 0, 100) then
				return false
			end
		end
		return true
	elseif name == "stars" then
		return Validate.isInteger(value, 1, 3)
	elseif name == "slot" then
		return Validate.isInteger(value, 1, 64)
	elseif name == "mutation" then -- Don Kritiko's mutations (CriticService; Config/Mutations ids only)
		return type(value) == "string" and Mutations.BY_ID[value] ~= nil
	end
	return false -- uid, itemId, golden, acquiredAt, crateId, boxId can't be changed after creation
end

-- Changes allowed fields of one item: state, stepIndex, stepScores, stars, slot, mutation.
-- All-or-nothing: every field is checked before anything is written. Returns ok, reason.
function InventoryService.Update(player: Player, uid: string, changes: { [string]: any }): (boolean, string?)
	local item = InventoryService.Get(player, uid)
	if item == nil then
		return false, "noItem"
	end
	if type(changes) ~= "table" then
		return false, "badChanges"
	end
	for name, value in changes do
		if not validField(name, value) then
			return false, "badField:" .. tostring(name)
		end
	end
	-- Moving an uncounted item (e.g. Unopened) into a counted state needs room.
	local newState = changes.state
	if newState and NOT_COUNTED[item.state] and not NOT_COUNTED[newState] and not InventoryService.HasRoom(player) then
		return false, "full"
	end
	for name, value in changes do
		if not DataService.Set(player, itemPath(uid) .. "." .. name, value) then
			return false, "saveFailed"
		end
	end
	if changes.state ~= nil and item.keep ~= nil then
		DataService.Set(player, itemPath(uid) .. ".keep", nil) -- moving an item puts it back to "for sale"
	end
	if changes.state ~= nil or item.state == "Exhibited" then
		CollectionBookService.RefreshRating(player) -- exhibits give rating points
	end
	return true, nil
end

-- A key set to nil is simply absent from a Lua table, so Update can't clear a field: use this for stars or slot.
function InventoryService.ClearField(player: Player, uid: string, name: string): boolean
	if (name ~= "stars" and name ~= "slot") or InventoryService.Get(player, uid) == nil then
		return false
	end
	return DataService.Set(player, itemPath(uid) .. "." .. name, nil)
end

-- Sells a Restored item for 70% of its base price (no wish, no tip). Returns ok, reason, amount.
-- The caller (remote handler) has already checked distance to the counter.
function InventoryService.QuickSell(player: Player, uid: string): (boolean, string?, number?)
	local item = InventoryService.Get(player, uid)
	if item == nil then
		return false, "noItem", nil
	end
	if item.state ~= "Restored" or type(item.stars) ~= "number" then
		return false, "notRestored", nil
	end
	if Items[item.itemId] and Items[item.itemId].sellable == false then
		return false, "notSellable", nil -- the story lantern (docs/24): a keepsake, never sold
	end
	if StolenItems.Is(player, uid) then
		return false, "stolen", nil -- a robber has it: reclaim it first (RobberService)
	end
	local amount = Formulas.quickSellPrice(item.itemId, item.stars, item.golden)
	if not Validate.isInteger(amount, 1) then
		return false, "noPrice", nil
	end
	if not EconomyService.CreditItemPayout(player, { [uid] = item }, amount, true) then
		return false, "removeFailed", nil
	end
	if Validate.isPlayer(player) then
		Remotes.SaleMade:FireClient(player, amount, false, 0)
	end
	return true, nil, amount
end

-- Disposes Dirty (not yet restored) items to free storage: removes each and pays Formulas.disposePrice. Only Dirty items count
-- (InProgress ones have work in them; restored / displayed ones are sold, not thrown away). Every uid is re-checked here, bad
-- ones are skipped. Returns how many were disposed and the total paid.
function InventoryService.Dispose(player: Player, uids: { string }): (number, number)
	local count, total = 0, 0
	local seen, expected = {}, {}
	for _, uid in uids do
		if isUid(uid) and not seen[uid] then
			seen[uid] = true
			local item = InventoryService.Get(player, uid)
			if item ~= nil and item.state == "Dirty" then
				local amount = Formulas.disposePrice(item.itemId, item.golden)
				if Validate.isInteger(amount, 1) then
					expected[uid] = item
					count += 1
					total += amount
				end
			end
		end
	end
	if count > 0 and not EconomyService.CreditItemPayout(player, expected, total, false) then
		return 0, 0
	end
	return count, total
end

-- What a customer pays for a shelf item before haggles, the till bonus and tips: Formulas.sellPrice x the shop's Display
-- Lights bonus. CashierService asks the same price at the till, so both always agree.
function InventoryService.SalePrice(player: Player, item: { [string]: any }, wishMatched: boolean?): number
	local price = Formulas.sellPrice(item.itemId, item.stars, item.golden, wishMatched == true)
	if price <= 0 then
		return price
	end
	local mult = Formulas.displayLightsMult(DataService.GetValue(player, "upgrades.DisplayLights"))
	mult *= Mutations.Mult(item.mutation) -- a mutated item (Don Kritiko) sells for more: x1.25 .. x3 (Config/Mutations)
	if StaffService then
		mult *= 1 + StaffService.SaleBonus(player) -- a hired Merchandiser (docs/17): +2% .. +8%, small on purpose
	end
	return math.max(1, math.floor(price * mult + 0.5))
end

-- A customer buys a Displayed item (called by CustomerService / DisplayService, Dev 3). The server works out the whole
-- price, so the caller can't invent one: price = sellPrice (wish x1.25 if wishMatched), + 10% if `checkout`, + a tip
-- (chance = 5% + 5% x shop rating stars + opts.tipBonus; amount 10-25% of the price).
-- opts: wishMatched (boolean), checkout (boolean), tipBonus (the customer type's tipBonus), random (tests only),
-- priceMult (number 0.5-1, optional, server-picked): an accepted haggle; price = round(price x priceMult).
-- bonusFraction (number, optional, the cashier result from CashierService, Dev 3 2026-11-23): replaces the checkout
-- bonus with round(price x fraction), clamped to -0.5..0.5; negative = an angry customer pays less. Server-picked only.
-- + the friend boost (FriendBoostService: 5% of the price per friend in the server, max 25%), + the Money Potion (+50%), + the
-- 2x Cash pass (+100%, Sean 2026-12-08, Ace OK). Boosts all ADD a share of the price; they never multiply each other.
-- Returns ok, reason, { price, bonus, tip, friend, potion, pass, total }. Reasons: noItem, notDisplayed, noPrice, removeFailed.
function InventoryService.CompleteSale(player: Player, uid: string, opts: { [string]: any }?): (boolean, string?, { [string]: number }?)
	opts = opts or {}
	local item = InventoryService.Get(player, uid)
	if item == nil then
		return false, "noItem", nil
	end
	if item.state ~= "Displayed" or type(item.stars) ~= "number" then
		return false, "notDisplayed", nil
	end
	local wishMatched = opts.wishMatched == true
	local price = InventoryService.SalePrice(player, item, wishMatched) -- includes the Display Lights bonus
	if not Validate.isInteger(price, 1) then
		return false, "noPrice", nil
	end

	-- a haggle the owner accepted (server-picked via CustomerService.SetPriceMult): the price is lower by that fraction
	if type(opts.priceMult) == "number" and opts.priceMult == opts.priceMult then
		price = math.max(1, math.floor(price * math.clamp(opts.priceMult, 0.5, 1) + 0.5))
	end
	local bonus = if opts.checkout == true then Formulas.checkoutBonus(price) else 0
	local fraction = opts.bonusFraction
	if type(fraction) == "number" and fraction == fraction then -- (fraction == fraction rejects NaN)
		bonus = math.floor(price * math.clamp(fraction, -0.5, 0.5) + 0.5)
	end
	local random: Random = opts.random or Random.new()
	local tip = 0
	local chance = Formulas.tipChance(CollectionBookService.GetRatingStars(player), opts.tipBonus)
	if opts.noTip ~= true and random:NextNumber() < chance then -- auto-checkout (owner didn't serve) gives no tip
		tip = Formulas.tipAmount(price, random:NextNumber(Economy.TipMinFraction, Economy.TipMaxFraction))
	end

	-- the friend boost (Sean 2026-11-29): +5% of the price per Roblox friend in the server, max 25% (FriendBoostService, Config)
	local friendFraction = if FriendBoostService then FriendBoostService.Fraction(player) else 0
	local friend = if friendFraction > 0 then math.max(1, math.floor(price * friendFraction + 0.5)) else 0
	-- the Money Potion (Sean 2026-12-08, Ace OK): +50% of the price while the boost runs (PotionService, Config.Potions)
	local potionFraction = if PotionService then PotionService.CashFraction(player) else 0
	local potion = if potionFraction > 0 then math.max(1, math.floor(price * potionFraction + 0.5)) else 0
	-- the 2x Cash pass (Sean 2026-12-08, Ace OK): + saleBonus (1 = +100%) of the price, forever (Config.Monetization DoubleCash)
	local passFraction = if MonetizationService and MonetizationService.Has(player, "DoubleCash") then (Monetization.BY_PASS.DoubleCash.saleBonus or 0) else 0
	local pass = if passFraction > 0 then math.max(1, math.floor(price * passFraction + 0.5)) else 0
	-- the group perk (Sean 2026-12-09): + GroupReward.SaleBonus of the price while in the community group. DF_Insider is set by
	-- GroupRewardService from Roblox's own membership check when the player joins, never by the client.
	local groupFraction = if typeof(player) == "Instance" and player:GetAttribute("DF_Insider") == true then (GroupReward.SaleBonus or 0) else 0
	local group = if groupFraction > 0 then math.max(1, math.floor(price * groupFraction + 0.5)) else 0
	local total = price + bonus + tip + friend + potion + pass + group
	if not Validate.isInteger(total, 1) then
		return false, "noPrice", nil
	end
	if not EconomyService.CreditItemPayout(player, { [uid] = item }, total, true) then
		return false, "removeFailed", nil
	end
	if DisplayService then
		DisplayService.SyncSlots(player) -- clear the shelf attributes after the item and payout are committed
	end
	Analytics.Step(player, Analytics.STEP.FirstSale)
	-- selling also gives a little XP (Sean, Ace OK 2026-11-29): Economy.SaleXpFraction of what restoring it gave
	local saleXp = Formulas.saleXp(item.itemId)
	if saleXp > 0 and EconomyService.AddXp then
		EconomyService.AddXp(player, saleXp)
	end
	if Validate.isPlayer(player) then
		Remotes.SaleMade:FireClient(player, total, wishMatched, tip)
	end
	return true, nil, { price = price, bonus = bonus, tip = tip, friend = friend, potion = potion, pass = pass, group = group, total = total }
end

function InventoryService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	PlotService = services.PlotService
	CollectionBookService = services.CollectionBookService
	DisplayService = services.DisplayService
	FriendBoostService = services.FriendBoostService
	PotionService = services.PotionService
	MonetizationService = services.MonetizationService
	StaffService = services.StaffService -- nil in tests that only pass the services they need
	log.info("Init")
end

local function parseDisposeList(list: any): { string }?
	if type(list) ~= "table" or #list == 0 or #list > Economy.DisposeMaxPerRequest then
		return nil
	end
	local length = #list
	local uids = table.create(length)
	local count = 0
	for index, uid in list do
		if not Validate.isInteger(index, 1, length) or not isUid(uid) then
			return nil
		end
		count += 1
		uids[index] = uid
	end
	if count ~= length then
		return nil
	end
	return uids
end

function InventoryService.Start()
	-- Quick Sell is OFF for players (Sean, Ace OK 2026-11-25): restored items sell only on a display shelf, to customers.
	-- The remote stays declared (other code and docs name it) and QuickSell() stays for tests / DevTools, but a request
	-- from a client is refused, so an exploiter can't skip the shelf either.
	Remotes.RequestQuickSell.OnServerEvent:Connect(function(player, uid, ...)
		local valid = select("#", ...) == 0 and isUid(uid)
		if not RemoteGuard.allow(player, "RequestQuickSell", 3, valid) then
			return
		end
		if Validate.isPlayer(player) then
			Remotes.Notify:FireClient(player, "Problem", "Restored items sell only on your display shelves.")
		end
	end)
	-- Dispose: the client sends a plain list of uids; everything else (state, price, ownership) is decided here.
	Remotes.RequestDisposeItems.OnServerEvent:Connect(function(player, list, ...)
		local uids = if select("#", ...) == 0 then parseDisposeList(list) else nil
		if not RemoteGuard.allow(player, "RequestDisposeItems", 2, uids ~= nil) or uids == nil then
			return
		end
		local count, total = InventoryService.Dispose(player, uids)
		if count > 0 and Validate.isPlayer(player) then
			Remotes.Notify:FireClient(player, "Sale", `Disposed {count} item{if count == 1 then "" else "s"} for ${total}`)
		end
	end)
	log.info("Start")
end

return InventoryService
