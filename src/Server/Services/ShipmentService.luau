-- ShipmentService.luau
-- Purpose: boxes of mystery items: Free Delivery, buying crates, rolling contents, opening boxes (docs/01 B1-B3).
-- Owner: Dev 1 (Ace). Depends on: DataService, EconomyService, InventoryService, CollectionBookService, PlotService,
-- Shared.Config (Crates, Items, Rarities, Economy). All rolls use Random.new() on the server (CLAUDE.md §4 rule 8).
-- Contents are rolled when the box is bought/claimed and saved as Unopened items; opening only reveals them.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local TownNews = require(script.Parent.Parent.Lib.TownNews)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Hours = require(ReplicatedStorage.Shared.Hours)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization) -- cashPrice: the VIP cash discount
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Conditions = require(ReplicatedStorage.Shared.Config.Conditions)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local ShipmentService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("ShipmentService", DEBUG)

local rng = Random.new()
local DataService, EconomyService, InventoryService, CollectionBookService, PlotService = nil, nil, nil, nil, nil
local EventService = nil -- mini events (Sean, 2026-11-29, Ace OK): Lucky Delivery odds; nil in tests

-- Rarity names from lowest to highest, so rolls are in a fixed order.
local rarityOrder: { string } = {}
for id in Rarities do
	table.insert(rarityOrder, id)
end
table.sort(rarityOrder, function(a, b)
	return Rarities[a].index < Rarities[b].index
end)

-- Item ids of one crate's tier and rarity, sorted so a seeded Random gives the same result every time. A crate with a
-- curated `pool` (Config/Crates, 2026-11-30 crate partitioning) only rolls items from that pool, of ANY tier: the pool is
-- authoritative, which is how the tier 3 crates inherit the Estate Sale tier 2 Commons / Uncommons / Rares.
local function itemsOf(crateId: string, rarity: string): { string }
	local crate = Crates[crateId]
	local ids = {}
	for id, def in Items do
		if def.rarity == rarity then
			if crate.pool ~= nil then
				if table.find(crate.pool, id) ~= nil then
					table.insert(ids, id)
				end
			elseif def.tier == crate.tier then
				table.insert(ids, id)
			end
		end
	end
	table.sort(ids)
	return ids
end

-- Picks one id from a pool. `crate.weights` (optional, Config/Crates 2026-11-30) gives per-item pull weights inside a
-- rarity (the tier 3 crates' two Epics pull 65 / 35); items without a weight count as 1. Uniform without weights.
local function pickFrom(crate, pool: { string }, r: Random): string
	local weights = crate.weights
	if weights == nil then
		return pool[r:NextInteger(1, #pool)]
	end
	local total = 0
	for _, id in pool do
		total += weights[id] or 1
	end
	local roll = r:NextNumber() * total
	local running = 0
	for _, id in pool do
		running += weights[id] or 1
		if roll < running then
			return id
		end
	end
	return pool[#pool]
end

-- Tests call this so the buying tests are deterministic (the Time Capsule chance uses the module Random).
function ShipmentService.SetRandom(random: Random)
	rng = random
end

-- Lucky Delivery (Sean, 2026-11-29, Ace OK): the crate's odds with Rare and up multiplied by `luck`; the lower rarities
-- (Common, Uncommon) give up the difference in proportion, so the total stays 100. Never more than the lower rarities have.
function ShipmentService.LuckyOdds(odds: { [string]: number }, luck: number): { [string]: number }
	local rareIndex = Rarities.Rare.index
	local high, low = 0, 0
	for rarity, chance in odds do
		if Rarities[rarity] and Rarities[rarity].index >= rareIndex then
			high += chance
		else
			low += chance
		end
	end
	local extra = math.min(high * (luck - 1), low) -- what the high rarities gain
	local out = {}
	for rarity, chance in odds do
		if Rarities[rarity] and Rarities[rarity].index >= rareIndex then
			out[rarity] = if high > 0 then chance + extra * (chance / high) else chance
		else
			out[rarity] = if low > 0 then chance - extra * (chance / low) else chance
		end
	end
	return out
end

-- Rolls ONE item for a crate: rarity from the crate's odds, then a random item of that rarity in the crate's tier,
-- then a 2% Golden chance and the condition roll (Config/Conditions). `random` is optional (tests pass a seeded Random). `luck` (optional,
-- Lucky Delivery) multiplies the Rare-and-up odds (LuckyOdds); `goldenMult` (optional, a Shooting Stars golden charm) multiplies
-- the Golden chance. Returns itemId, golden, condition (the condition axis: nil for most items, never on special pulls).
function ShipmentService.RollItem(crateId: string, random: Random?, luck: number?, goldenMult: number?): (string?, boolean, string?)
	local crate = Crates[crateId]
	if crate == nil then
		return nil, false
	end
	local r = random or rng

	-- Special pulls 0, SECRET then MYTHIC (2026-11-20): rarer than a Relic, checked before it; never Golden.
	for _, special in { { "Secret", Economy.SecretChance }, { "Mythic", Economy.MythicChance } } do
		local chance = special[2] and special[2][crateId]
		if chance and r:NextNumber() < chance then
			local pool = itemsOf(crateId, special[1])
			if #pool > 0 then
				return pickFrom(crate, pool, r), false
			end
		end
	end

	-- Special pull 1, LOST MASTERPIECE: a tiny chance per item to be a Relic. Checked first; never Golden; Free Delivery has no entry.
	local relicChance = Economy.RelicChance[crateId]
	if relicChance and r:NextNumber() < relicChance then
		local relics = itemsOf(crateId, "Relic")
		if #relics > 0 then
			return pickFrom(crate, relics, r), false
		end
	end

	local odds = crate.odds
	if luck and luck > 1 then
		odds = ShipmentService.LuckyOdds(crate.odds, luck)
	end
	local roll = r:NextNumber() * 100
	local running = 0
	local chosen = nil
	for _, rarity in rarityOrder do
		local chance = odds[rarity] or 0
		if chance > 0 then
			running += chance
			if roll < running then
				chosen = rarity
				break
			end
		end
	end
	if chosen == nil then -- rounding at the very top of the range: use the highest rarity with a chance
		for i = #rarityOrder, 1, -1 do
			if (odds[rarityOrder[i]] or 0) > 0 then
				chosen = rarityOrder[i]
				break
			end
		end
	end

	local pool = itemsOf(crateId, chosen)
	if #pool == 0 then
		log.warn("no items for", crateId, "tier", crate.tier, chosen)
		return nil, false, nil
	end
	local itemId = pickFrom(crate, pool, r)
	local golden = r:NextNumber() < Economy.GoldenChance * (goldenMult or 1)
	-- the condition axis (Config/Conditions, 2026-11-30): a crate-rolled trait that multiplies the sale price and may add
	-- restoration steps. Rolled only for normally-rolled items; special pulls (Relic, Mythic, Secret) stay clean.
	local condition = Conditions.Roll(r)
	return itemId, golden, condition
end

-- Adds one box (a crate's worth of Unopened items) to the inventory. Returns the uids, or nil plus a reason.
local function addBox(player: Player, crateId: string, luck: number?): ({ string }?, string?)
	local crate = Crates[crateId]
	local boxId = HttpService:GenerateGUID(false)
	local uids: { string } = {}
	-- a golden charm (Shooting Stars mini event) doubles the Golden chance of every item in this one crate, then is used up
	local goldenMult = 1
	if EventService then
		if DataService.IsPreparingReward and DataService.IsPreparingReward(player) then
			goldenMult = EventService.CharmMultiplier(player)
			if EventService.Charms(player) > 0 then
				DataService.AfterRewardCommit(player, function() EventService.UseCharm(player) end)
			end
		else
			goldenMult = EventService.UseCharm(player)
		end
	end
	for _ = 1, crate.itemCount do
		local itemId, golden, condition = ShipmentService.RollItem(crateId, nil, luck, goldenMult)
		local uid = itemId and InventoryService.Add(player, itemId, {
			state = "Unopened",
			golden = golden,
			condition = condition,
			crateId = crateId,
			boxId = boxId,
		})
		if uid == nil then
			for _, added in uids do -- undo the partial box
				InventoryService.Remove(player, added)
			end
			return nil, "addFailed"
		end
		table.insert(uids, uid)
	end
	return uids, nil
end

-- ===== Held-back find banners (docs/20, reveal cutscene) =====
-- A Relic / Mythic / Secret find is announced to the whole server, but the opener first watches the reveal cutscene, and
-- the banner would spoil it. So the banner waits here until the opener's client says the cutscene is over
-- (RequestAnnounceFind), or ANNOUNCE_FALLBACK seconds pass, or the opener leaves: it always goes out, exactly once.
-- The third Announcement argument lets FindBeamController light a beam over the finder's shop.
local ANNOUNCE_FALLBACK = 120
local heldFinds: { [any]: { [string]: { text: string, rarity: string, itemId: string } } } = {}

local function releaseFind(player: any, uid: string)
	local held = heldFinds[player]
	local find = held and held[uid]
	if find == nil then
		return false
	end
	held[uid] = nil
	local userId = if Validate.isPlayer(player) then player.UserId else 0
	Remotes.Announcement:FireAllClients(find.text, find.rarity, { find = true, userId = userId, itemId = find.itemId })
	TownNews.Post(find.text, "find")
	return true
end

local function holdFind(player: any, uid: string, text: string, rarity: string, itemId: string)
	heldFinds[player] = heldFinds[player] or {}
	heldFinds[player][uid] = { text = text, rarity = rarity, itemId = itemId }
	task.delay(ANNOUNCE_FALLBACK, function()
		releaseFind(player, uid)
	end)
end

local function notify(player: any, kind: string, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

-- Special pull 2, TIME CAPSULE: a bought crate may hold a sealed capsule = extra bonus items from better odds (Rare, Epic, Legendary).
-- The bonus items join the same box (same boxId), so the box simply holds more items; no new data field and no new remote.
-- Returns how many bonus items were added (0 if the crate had no capsule or nothing could be added).
function ShipmentService.MaybeAddTimeCapsule(player: Player, crateId: string, boxUids: { string }, random: Random?): number
	local chance = Economy.TimeCapsuleChance[crateId]
	local crate = Crates[crateId]
	local r = random or rng
	if chance == nil or crate == nil or r:NextNumber() >= chance or #boxUids == 0 then
		return 0
	end
	local first = InventoryService.Get(player, boxUids[1])
	local boxId = first and first.boxId
	local added = 0
	for _ = 1, Economy.TimeCapsuleBonusItems do
		local roll = r:NextNumber() * 100
		local running, chosen = 0, "Rare"
		for _, rarity in { "Rare", "Epic", "Legendary" } do
			running += Economy.TimeCapsuleOdds[rarity] or 0
			if roll < running then
				chosen = rarity
				break
			end
		end
		local pool = itemsOf(crateId, chosen)
		if #pool > 0 then
			local uid = InventoryService.Add(player, pickFrom(crate, pool, r), {
				state = "Unopened",
				golden = r:NextNumber() < Economy.GoldenChance,
				crateId = crateId,
				boxId = boxId,
			})
			if uid then
				table.insert(boxUids, uid)
				added += 1
			end
		end
	end
	if added > 0 then
		notify(player, "Delivery", "⏳ TIME CAPSULE! Your crate held a sealed capsule: bonus treasures inside!")
	end
	return added
end

-- How many unopened boxes may wait at this player's door (Economy.MaxWaitingBoxes, more with the Delivery Van).
local function maxBoxes(player: Player): number
	return Formulas.maxWaitingBoxes(DataService.GetValue(player, "upgrades.DeliveryVan"))
end

-- "Clear the delivery spot" rule (Sean, 2026-11-29): once the pile is full (maxBoxes), no new box arrives (bought, free or reward)
-- until EVERY waiting box is opened; opening one box no longer frees a slot straight away. Worked out from the boxes and kept in
-- server memory only (nothing saved: rejoining with a part-opened pile just unlocks it, which is harmless). Mirrored on the
-- Player attribute DeliveriesLocked so the box sign at the door can tell the player (DiscoveryController).
local lockedUntilClear: { [any]: boolean } = {}
local function deliveriesLocked(player: Player): boolean
	local boxes = InventoryService.CountWaitingBoxes(player)
	if boxes == 0 then
		lockedUntilClear[player] = nil
	elseif boxes >= maxBoxes(player) then
		lockedUntilClear[player] = true
	end
	local locked = lockedUntilClear[player] == true
	if Validate.isPlayer(player) and player:GetAttribute("DeliveriesLocked") ~= (locked or nil) then
		player:SetAttribute("DeliveriesLocked", locked or nil)
	end
	return locked
end
ShipmentService.DeliveriesLocked = deliveriesLocked -- for the tests

-- The Warehouse supply counter (a Part placed in Studio). nil if this place has no warehouse.
local function supplyCounter(): BasePart?
	local env = workspace:FindFirstChild("Environment")
	local districts = env and env:FindFirstChild("Districts")
	local warehouse = districts and districts:FindFirstChild("Warehouse")
	local counter = warehouse and warehouse:FindFirstChild("SupplyCounter")
	return if counter and counter:IsA("BasePart") then counter else nil
end

-- True when the player is close enough to the Warehouse supply counter to buy crates (Economy.SupplyMaxStuds).
function ShipmentService.IsNearSupply(player: Player): boolean
	local counter = supplyCounter()
	return counter ~= nil and Validate.withinDistance(player, counter, Economy.SupplyMaxStuds)
end

-- Buys a crate with cash. Returns ok, reason, uids.
-- Reasons: unknown, free (use the free delivery), comingSoon, noData, level, tooManyBoxes (pile full or not yet cleared), cash, addFailed.
function ShipmentService.BuyCrate(player: Player, crateId: string): (boolean, string?, { string }?)
	if not Validate.isConfigId(crateId, Crates) then
		return false, "unknown", nil
	end
	local crate = Crates[crateId]
	if crate.price <= 0 then
		return false, "free", nil
	end
	-- shown in the Supply window, not sold yet (Config/Crates, 2026-11-29). Studio sells them anyway so the team can test them
	-- (2026-12-04, Ace); the live game still refuses until comingSoon is removed in Config/Crates.
	if crate.comingSoon and not game:GetService("RunService"):IsStudio() then
		return false, "comingSoon", nil
	end
	local level = DataService.GetValue(player, "level")
	if type(level) ~= "number" then
		return false, "noData", nil
	end
	if level < crate.requiredLevel then
		return false, "level", nil
	end
	if deliveriesLocked(player) then
		return false, "tooManyBoxes", nil
	end
	local price = Monetization.cashPrice(crate.price, DataService.GetValue(player, "entitlements")) -- VIP pays 10% less
	if not EconomyService.Spend(player, price, "Shop", crateId) then
		return false, "cash", nil
	end
	-- Lucky Delivery (mini event): better odds for crates bought right now
	local luck = if EventService then EventService.CrateLuck(player) else 1
	local uids, reason = addBox(player, crateId, luck)
	if uids == nil then
		EconomyService.AddCash(player, price, "Refund")
		return false, reason, nil
	end
	if luck > 1 and EventService then
		local rares = 0
		for _, uid in uids do
			local item = InventoryService.Get(player, uid)
			local def = item and Items[item.itemId]
			if def and Rarities[def.rarity] and Rarities[def.rarity].index >= Rarities.Rare.index then
				rares += 1
			end
		end
		local counted, err = pcall(EventService.RecordCrate, player, rares)
		if not counted then
			log.warn("event RecordCrate failed:", tostring(err))
		end
	end
	ShipmentService.MaybeAddTimeCapsule(player, crateId, uids)
	deliveriesLocked(player) -- the box that fills the pile locks it
	-- the tutorial's "buy a crate" step reads this (Shared/Tutorial, Sean + Ace OK 2026-11-29)
	DataService.Set(player, "stats.cratesBought", (DataService.GetValue(player, "stats.cratesBought") or 0) + 1)
	log.info(`bought {crateId}: {#uids} items`)
	notify(player, "Delivery", "Crate delivered!")
	return true, nil, uids
end

-- Gives one crate for free as a reward (daily login: DailyRewardService). Same waiting-box limit as buying; the caller
-- picks a crate the player has unlocked (Shared.Daily.crateFor). Reasons: unknown, tooManyBoxes, addFailed. Returns ok, reason, uids.
function ShipmentService.GrantCrate(player: Player, crateId: string): (boolean, string?, { string }?)
	if not Validate.isConfigId(crateId, Crates) then
		return false, "unknown", nil
	end
	if deliveriesLocked(player) then
		return false, "tooManyBoxes", nil
	end
	local uids, reason = addBox(player, crateId)
	if uids == nil then
		return false, reason, nil
	end
	local function publish()
		deliveriesLocked(player)
		log.info(`granted {crateId}: {#uids} items`)
		notify(player, "Delivery", `{Crates[crateId].name or crateId} delivered!`)
	end
	if DataService.IsPreparingReward and DataService.IsPreparingReward(player) then
		DataService.AfterRewardCommit(player, publish)
	else
		publish()
	end
	return true, nil, uids
end

-- Claims the free delivery if the timer has elapsed and no free box is waiting.
-- Reasons: noData, tooSoon, alreadyWaiting, tooManyBoxes, addFailed. Returns ok, reason, uids.
local function prepareFreeDelivery(player: Player, now: number?): (boolean, string?, { string }?)
	local last = DataService.GetValue(player, "timers.lastFreeDelivery")
	if type(last) ~= "number" then
		return false, "noData", nil
	end
	local time = now or os.time()
	if time - last < Formulas.freeDeliverySeconds(DataService.GetValue(player, "upgrades.DeliveryVan")) then
		return false, "tooSoon", nil
	end
	local _, freeWaiting = InventoryService.CountWaitingBoxes(player)
	if freeWaiting >= Economy.FreeDeliveryMaxWaiting then
		return false, "alreadyWaiting", nil
	end
	if deliveriesLocked(player) then
		return false, "tooManyBoxes", nil
	end
	local uids, reason = addBox(player, "FreeDelivery")
	if uids == nil then
		return false, reason, nil
	end
	if not DataService.Set(player, "timers.lastFreeDelivery", time) then return false, "saveFailed", nil end
	DataService.AfterRewardCommit(player, function()
		deliveriesLocked(player)
		notify(player, "Delivery", "Free delivery arrived!")
	end)
	return true, nil, uids
end

-- A brand-new player (never had a free delivery) gets the guaranteed first box: Economy.FirstBoxItemId, not golden.
function ShipmentService.ClaimFreeDelivery(player: Player, now: number?)
	return DataService.CommitReward(player, function() return prepareFreeDelivery(player, now) end)
end

function ShipmentService.GrantFirstBox(player: Player): boolean
	local last = DataService.GetValue(player, "timers.lastFreeDelivery")
	if last ~= 0 then
		return false -- nil = no data, otherwise they already had their first delivery
	end
	local uid = InventoryService.Add(player, Economy.FirstBoxItemId, {
		state = "Unopened",
		golden = false,
		crateId = "FreeDelivery",
		boxId = HttpService:GenerateGUID(false),
	})
	if uid == nil then
		return false
	end
	DataService.Set(player, "timers.lastFreeDelivery", os.time())
	log.info(`first box for {player.Name}`)
	return true
end

-- Auto sell (Sean, Ace OK 2026-11-25): true if this player switched on auto sell for the item's rarity in Settings.
-- Only rarities listed in Economy.AutoSellRarities count (Legendary and up never) and never Golden items. Everything is
-- OFF until the player switches it on. Reads the SAVED setting, never anything the client sends.
local function shouldAutoSell(player: Player, def, golden: boolean): boolean
	if def == nil or golden == true or table.find(Economy.AutoSellRarities, def.rarity) == nil then
		return false
	end
	return DataService.GetValue(player, "settings.autoSell" .. def.rarity) == true
end

-- Opens an Unopened item: it becomes Dirty (needs inventory room), the collection records it, first finds pay a bonus.
-- With auto sell on for its rarity it is sold at once for the Dispose price instead (no room needed).
-- Returns ok, reason, info = { itemId, golden, isNew, bonus, autoSold } (autoSold = cash paid, 0 = kept).
function ShipmentService.OpenBox(player: Player, uid: string): (boolean, string?, { [string]: any }?)
	local item = InventoryService.Get(player, uid)
	if item == nil then
		return false, "noItem", nil
	end
	if item.state ~= "Unopened" then
		return false, "notUnopened", nil
	end
	local def = Items[item.itemId]

	local autoSold = 0
	if shouldAutoSell(player, def, item.golden) then
		local amount = Formulas.disposePrice(item.itemId, item.golden)
		if amount > 0 and InventoryService.Remove(player, uid) then
			EconomyService.AddCash(player, amount, "Dispose")
			autoSold = amount
			log.info(`{player.Name}: auto-sold {item.itemId} ({def.rarity}) for ${amount}`)
		end
	end
	if autoSold == 0 then
		local ok, reason = InventoryService.Update(player, uid, { state = "Dirty" })
		if not ok then
			if reason == "full" then
				notify(player, "Info", "Your inventory is full. Sell something or buy Storage Racks.")
			end
			return false, reason, nil
		end
	end

	Analytics.Step(player, Analytics.STEP.OpenedBox)
	local isNew = CollectionBookService.RecordFound(player, item.itemId, item.golden) == true
	local bonus = 0
	if isNew then
		bonus = Rarities[def.rarity].firstFindBonus[def.tier] or 0
		if bonus > 0 then
			EconomyService.AddCash(player, bonus, "Bonus")
		end
	end

	deliveriesLocked(player) -- opening the last waiting box unlocks ordering again
	if Validate.isPlayer(player) then
		Remotes.BoxOpened:FireClient(player, uid, item.itemId, item.golden, isNew, autoSold, item.condition)
	end
	if def.rarity == "Secret" or def.rarity == "Mythic" then
		local name = if Validate.isPlayer(player) then player.DisplayName else tostring(player.Name)
		local headline = if def.rarity == "Secret" then "🔒 SECRET FIND!!" else "🌌 MYTHIC FIND!"
		holdFind(player, uid, `{headline} {name} unearthed {def.name}!`, def.rarity, item.itemId)
	elseif def.rarity == "Relic" then
		-- unique wording for the rarest pull in the game, shown to everyone on the server
		local name = if Validate.isPlayer(player) then player.DisplayName else tostring(player.Name)
		holdFind(player, uid, `✨ LOST MASTERPIECE! {name} unearthed the {def.name}!`, def.rarity, item.itemId)
	elseif def.rarity == "Legendary" then
		local name = if Validate.isPlayer(player) then player.DisplayName else tostring(player.Name)
		Remotes.Announcement:FireAllClients(`{name} found a Legendary {def.name}!`, def.rarity, { find = true, userId = player.UserId, itemId = item.itemId }) -- find: the plate says "LEGENDARY FIND" (FindBeamController lights a short gold beam, docs/39 stage 3)
		TownNews.Post(`{name} found a Legendary {def.name}!`, "find")
	end
	return true, nil, { itemId = item.itemId, golden = item.golden, isNew = isNew, bonus = bonus, autoSold = autoSold }
end

function ShipmentService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	InventoryService = services.InventoryService
	CollectionBookService = services.CollectionBookService
	PlotService = services.PlotService
	EventService = services.EventService
	log.info("Init")
end

function ShipmentService.Start()
	Remotes.RequestOpenBox.OnServerEvent:Connect(function(player, uid, ...)
		local valid = select("#", ...) == 0 and RemoteGuard.isUid(uid)
		if not RemoteGuard.allow(player, "RequestOpenBox", 3, valid) then
			return
		end
		-- Boxes are opened at the door: the player must be near their own DeliveryPoint.
		local plot = PlotService.GetPlot(player)
		local point = plot and plot:FindFirstChild("DeliveryPoint")
		if point == nil or not Validate.withinDistance(player, point, Economy.InteractMaxStuds) then
			return
		end
		ShipmentService.OpenBox(player, uid)
	end)

	Remotes.RequestBuyCrate.OnServerEvent:Connect(function(player, crateId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(crateId, 64) and Validate.isConfigId(crateId, Crates)
		if not RemoteGuard.allow(player, "RequestBuyCrate", 3, valid) then
			return
		end
		if not Hours.marketOpenFor(player) then
			Remotes.Notify:FireClient(player, "Problem", "The Warehouse Market is closed. It opens at " .. Hours.format(Hours.MARKET_OPEN) .. ".")
			return
		end
		-- Crates are sold at the Supply Warehouse (Environment.Districts.Warehouse.SupplyCounter), not from anywhere:
		-- the player has to walk there. The server checks it so the client can't skip the walk.
		if not ShipmentService.IsNearSupply(player) then
			notify(player, "Info", "📦 Crates are sold at the Supply Warehouse, at the south end of Workshop Lane.")
			return
		end
		local ok, reason = ShipmentService.BuyCrate(player, crateId)
		if not ok and reason == "cash" then
			notify(player, "Info", "Not enough cash for that crate.")
		elseif not ok and reason == "tooManyBoxes" then
			notify(player, "Info", "📦 Your delivery spot is full. Open ALL your waiting boxes before ordering more.")
		elseif not ok and reason == "level" then
			notify(player, "Info", `Reach level {Crates[crateId].requiredLevel} to order that crate.`)
		elseif not ok and reason == "comingSoon" then
			notify(player, "Info", `The {Crates[crateId].name} is coming soon!`)
		end
	end)

	Remotes.RequestClaimFreeDelivery.OnServerEvent:Connect(function(player, ...)
		local valid = select("#", ...) == 0
		if not RemoteGuard.allow(player, "RequestClaimFreeDelivery", 2, valid) then
			return
		end
		local plot = PlotService.GetPlot(player)
		local point = plot and plot:FindFirstChild("DeliveryPoint")
		if point == nil or not Validate.withinDistance(player, point, Economy.InteractMaxStuds) then
			return
		end
		ShipmentService.ClaimFreeDelivery(player)
	end)

	-- New players get their guaranteed first box once their data is loaded.
	DataService.OnPlayerLoaded(function(player)
		ShipmentService.GrantFirstBox(player)
		deliveriesLocked(player) -- a full pile saved from last time is locked again
	end)
	-- the reveal cutscene is over on the opener's screen: release that find's banner (only a find held for this player, once)
	Remotes.RequestAnnounceFind.OnServerEvent:Connect(function(player, uid, ...)
		local valid = select("#", ...) == 0 and RemoteGuard.isUid(uid)
		if not RemoteGuard.allow(player, "RequestAnnounceFind", 5, valid) then
			return
		end
		releaseFind(player, uid)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lockedUntilClear[player] = nil
		-- leaving mid-cutscene: their finds are still announced
		for uid in heldFinds[player] or {} do
			releaseFind(player, uid)
		end
		heldFinds[player] = nil
	end)
	log.info("Start")
end

return ShipmentService
