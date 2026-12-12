-- StaffService.luau (ServerScriptService.Server.Services.StaffService)
-- Purpose: temporary staff (docs/17). On some nights new staff sit at a jeepney stop; players buy them there with CASH (Buy) and
-- put them to work from the Staff window (Equip). A shift = 30 minutes ONLINE and can't be stopped; then they go back to the
-- player's list, and after 3 shifts they leave. The Restorer finishes dirty items for you (server rolls the score, half XP); the
-- Merchandiser refills empty shelf spots and adds a small share to every sale price. The server decides everything.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Config.Staff, Shared.StaffRules, DataService, EconomyService,
-- InventoryService, DisplayService, RestorationService, PlotService, CustomerService (read only: wishes for the Legendary
-- Merchandiser), StorageShelfService (read only: which storage slot shows an item), Shared.Hours (night rush). Remotes: RequestBuyStaff, RequestEquipStaff.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Staff = require(Shared.Config.Staff)
local StaffRules = require(Shared.StaffRules)
local Items = require(Shared.Config.Items)
local Formulas = require(Shared.Formulas)
local Hours = require(Shared.Hours)
local Remotes = require(Shared.Remotes)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local StolenItems = require(script.Parent.Parent.Lib.StolenItems)
local Validate = require(script.Parent.Parent.Lib.Validate)

local DEBUG = RunService:IsStudio()

local StaffService = {}

local DataService, EconomyService, InventoryService, DisplayService, RestorationService, PlotService = nil, nil, nil, nil, nil, nil
local StorageShelfService = nil -- read only: SlotOf (where the staff NPC walks to pick an item up)
local CustomerService = nil -- read only: the Legendary Merchandiser looks at what customers in the shop are wishing for

local ROLE_KEY = { Restorer = "restorer", Merchandiser = "merchandiser" }
local ROLE_ICON = { Restorer = "🧽", Merchandiser = "🏷️" }

-- In memory only (a job in progress is not worth saving: the item stays Dirty until the staff finishes it).
local clocks: { [Player]: { [string]: number } } = {} -- seconds into the current shift per role key, since the last save
local lastSaved: { [Player]: number } = {}
local jobs: { [Player]: { uid: string, pickAt: number, finishAt: number, info: string } } = {} -- the Restorer's current item
local carries: { [Player]: { uid: string, untilAt: number, info: string } } = {} -- just finished, on its way to the Ready shelf
local trips: { [Player]: { uid: string, slot: number, pickAt: number, placeAt: number, info: string } } = {} -- the Merchandiser's walk
local freeSince: { [Player]: number } = {} -- when the Merchandiser first saw an empty shelf spot
local shownOn: { [Player]: Model } = {} -- the plot whose staff attributes we set (cleared when the player leaves)

local function log(...)
	if DEBUG then
		print("[StaffService]", ...)
	end
end

local function say(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, kind or "Info", text)
end

local function rarityOf(player: Player, roleKey: string): string
	local value = DataService.GetValue(player, "staff." .. roleKey .. ".rarity")
	return if type(value) == "string" then value else ""
end

-- The rarity of the hired Merchandiser ("" = none). InventoryService.SalePrice adds StaffRules.saleBonus of it.
function StaffService.SaleBonus(player: Player): number
	local rarity = rarityOf(player, "merchandiser")
	return if rarity ~= "" then StaffRules.saleBonus(rarity) else 0
end

-- Shops closed for this player = the night rush (staff work faster, docs/17).
local function isNight(player: Player): boolean
	return not Hours.shopOpenFor(player)
end

-- True while a staff NPC is holding this item, so StorageShelfService leaves it off the shelves. Display only: the item's saved
-- state does not change until the job or the trip is done.
function StaffService.IsCarried(player: Player, uid: string): boolean
	local now = os.clock()
	local job, carry, trip = jobs[player], carries[player], trips[player]
	return (job ~= nil and job.uid == uid and now >= job.pickAt)
		or (carry ~= nil and carry.uid == uid and now < carry.untilAt)
		or (trip ~= nil and trip.uid == uid and now >= trip.pickAt)
end

local function storageSlotOf(player: Player, uid: string): number
	return StorageShelfService and StorageShelfService.SlotOf(player, uid) or 0 -- 0 = not on a shelf ("+N more")
end

-- ===== leaving / shifts ==========================================================================================================

local function dismiss(player: Player, roleKey: string)
	DataService.Set(player, "staff." .. roleKey, { rarity = "", shiftsLeft = 0, secondsIntoShift = 0 })
	if clocks[player] then
		clocks[player][roleKey] = nil
	end
	if roleKey == "restorer" then
		jobs[player], carries[player] = nil, nil
	else
		freeSince[player], trips[player] = nil, nil
	end
end

-- How many staff a player has, the working ones included.
local function staffCount(player: Player): number
	local n = 0
	for _ in DataService.GetValue(player, "staff.owned") or {} do
		n += 1
	end
	for _, roleKey in ROLE_KEY do
		if rarityOf(player, roleKey) ~= "" then
			n += 1
		end
	end
	return n
end

local function addOwned(player: Player, role: string, rarity: string, shiftsLeft: number): boolean
	local id = HttpService:GenerateGUID(false)
	return DataService.Set(player, "staff.owned." .. id, { role = role, rarity = rarity, shiftsLeft = shiftsLeft, boughtAt = os.time() })
end

-- A shift is over: they go back to the player's staff list with one shift less, or leave for good after the last one.
local function endShift(player: Player, roleKey: string, roleName: string)
	local left = (DataService.GetValue(player, "staff." .. roleKey .. ".shiftsLeft") or 0) - 1
	local rarity = rarityOf(player, roleKey)
	if left <= 0 then
		dismiss(player, roleKey)
		say(player, `{ROLE_ICON[roleName]} Your {rarity} {roleName} finished their last shift and went home. New staff wait at the jeepney stops.`, "Info")
		log(player.Name, roleName, "left")
		return
	end
	if not addOwned(player, roleName, rarity, left) then
		return -- not saved: they stay at work and this is tried again on the next tick
	end
	dismiss(player, roleKey)
	say(player, `{ROLE_ICON[roleName]} Shift done! Your {rarity} {roleName} has {left} shift{if left == 1 then "" else "s"} left. Equip them again from Staff.`, "Good")
	log(player.Name, roleName, "shift done,", left, "left")
end

-- Admin / tests: counts the current shift as finished right now.
function StaffService.SkipShift(player: Player, roleName: string): boolean
	local roleKey = ROLE_KEY[roleName]
	if roleKey == nil or rarityOf(player, roleKey) == "" then
		return false
	end
	endShift(player, roleKey, roleName)
	return true
end

-- ===== hiring ====================================================================================================================

-- Puts staff straight to work without paying (Equip, admin command, tests). Returns ok, reason.
function StaffService.Grant(player: Player, roleName: string, rarity: string, shiftsLeft: number?): (boolean, string?)
	local roleKey = ROLE_KEY[roleName]
	if roleKey == nil then
		return false, "badRole"
	end
	if not table.find(Staff.Rarities, rarity) then
		return false, "badRarity"
	end
	if not DataService.Set(player, "staff." .. roleKey, { rarity = rarity, shiftsLeft = shiftsLeft or Staff.ShiftsPerHire, secondsIntoShift = 0 }) then
		return false, "saveFailed"
	end
	clocks[player] = clocks[player] or {}
	clocks[player][roleKey] = 0
	if roleKey == "restorer" then
		jobs[player], carries[player] = nil, nil
	else
		freeSince[player], trips[player] = nil, nil
	end
	return true, nil
end

-- ===== the jeepney stop stock ====================================================================================================

local stockId = 0 -- the stock on the bench right now (StaffRules.stock); every client reads it from Workspace.StaffStockId
local stockNight = 0
local extraStocks = 0 -- admin / tests: /staffstock brings a new one without waiting for a night

function StaffService.StockId(): number
	return stockId
end

local function benchOf(stop: string): BasePart?
	local town = workspace:FindFirstChild("TownT2")
	local transit = town and town:FindFirstChild("Transit")
	local stops = transit and transit:FindFirstChild("JeepStops")
	local shed = stops and stops:FindFirstChild("Shed_" .. stop)
	local seat = shed and shed:FindFirstChild("BenchSeat")
	return if seat and seat:IsA("BasePart") then seat else nil
end

local function refreshStock(announce: boolean)
	local night = StaffRules.stockNight(workspace:GetServerTimeNow())
	if night ~= stockNight then
		stockNight, extraStocks = night, 0
	end
	local id = stockNight * 100 + extraStocks
	if id == stockId then
		return
	end
	stockId = id
	local stock = StaffRules.stock(id)
	local bench = benchOf(stock.stop)
	-- the place first: a client far away has not streamed the stop in, but its guide pin needs to know where it is
	workspace:SetAttribute("StaffStockAt", if bench then bench.Position else nil)
	workspace:SetAttribute("StaffStockId", id)
	log("new stock", id, "at", stock.stop, #stock.list, "people")
	if announce then
		for _, player in Players:GetPlayers() do
			if not player:GetAttribute("DF_Newcomer") then
				say(player, `🧳 New staff arrived! They wait at the {stock.stop} jeepney stop. Tap Staff, then Show me.`, "Event")
			end
		end
	end
end

-- Admin / tests: a new stock right now.
function StaffService.NewStock(): string
	extraStocks += 1
	refreshStock(true)
	return StaffRules.stock(stockId).stop
end

local function nearBench(player: Player, stop: string): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local seat = benchOf(stop)
	return root ~= nil and seat ~= nil and (root.Position - seat.Position).Magnitude <= Staff.BuyReach
end

-- Buy the person in place `slot` on the bench. They go to the player's staff list. Each player can buy each person once.
-- Reasons: disabled, badSlot, noData, gone, tooFar, level, full, tooPoor, saveFailed. skipDistance = tests only.
function StaffService.Buy(player: Player, slot: any, skipDistance: boolean?): (boolean, string?)
	if not Staff.Enabled then
		return false, "disabled"
	end
	if not Validate.isInteger(slot, 1, Staff.StockMax) then
		return false, "badSlot"
	end
	local level = EconomyService.GetLevel(player)
	if level == nil then
		return false, "noData"
	end
	-- who sits there is worked out here from the stock id: nothing the client says about price or rarity is used
	local stock = StaffRules.stock(stockId)
	local candidate = stock.list[slot]
	if candidate == nil then
		return false, "gone"
	end
	local mine = DataService.GetValue(player, "staff.stock") or {}
	local bought = if mine.id == stockId and type(mine.bought) == "table" then table.clone(mine.bought) else {}
	if bought[tostring(slot)] then
		return false, "gone"
	end
	if not skipDistance and not nearBench(player, stock.stop) then
		return false, "tooFar"
	end
	if not StaffRules.unlocked(candidate.rarity, level) then
		return false, "level"
	end
	if staffCount(player) >= Staff.MaxOwned then
		return false, "full"
	end
	if not EconomyService.Spend(player, candidate.price, "StaffHire", candidate.role .. candidate.rarity) then
		return false, "tooPoor"
	end
	bought[tostring(slot)] = true
	-- "already bought" first: if the second write fails the cash comes back and the mark is taken off again
	local marked = DataService.Set(player, "staff.stock", { id = stockId, bought = bought })
	if not marked or not addOwned(player, candidate.role, candidate.rarity, Staff.ShiftsPerHire) then
		bought[tostring(slot)] = nil
		DataService.Set(player, "staff.stock", { id = stockId, bought = bought })
		EconomyService.AddCash(player, candidate.price, "StaffHireRefund")
		return false, "saveFailed"
	end
	say(player, `{ROLE_ICON[candidate.role]} You hired a {candidate.rarity} {candidate.role} for {Staff.ShiftsPerHire} shifts! Tap Staff to put them to work.`, "Good")
	log(player.Name, "bought", candidate.rarity, candidate.role, "for", candidate.price)
	return true, nil
end

-- Put an owned staff member to work. They stay until the shift ends: there is no way to take them off before that.
-- Reasons: badId, notOwned, busy, saveFailed.
function StaffService.Equip(player: Player, id: any): (boolean, string?)
	if type(id) ~= "string" or #id > 40 or string.find(id, "[^%w%-]") then
		return false, "badId"
	end
	local entry = DataService.GetValue(player, "staff.owned." .. id)
	local roleKey = type(entry) == "table" and ROLE_KEY[entry.role]
	if not roleKey or not table.find(Staff.Rarities, entry.rarity) then
		return false, "notOwned"
	end
	if rarityOf(player, roleKey) ~= "" then
		return false, "busy"
	end
	local role, rarity, left = entry.role, entry.rarity, entry.shiftsLeft
	if not DataService.Set(player, "staff.owned." .. id, nil) then
		return false, "saveFailed"
	end
	if not StaffService.Grant(player, role, rarity, left) then
		addOwned(player, role, rarity, left) -- give them back
		return false, "saveFailed"
	end
	say(player, `{ROLE_ICON[role]} Your {rarity} {role} started a shift. They stay until it ends.`, "Good")
	log(player.Name, "equipped", rarity, role, left, "shifts left")
	return true, nil
end

-- Admin / tests only: takes the working staff of a role away (players can't: a shift runs until it ends). Reasons: badRole, nobody.
function StaffService.Fire(player: Player, roleName: any): (boolean, string?)
	local roleKey = if type(roleName) == "string" then ROLE_KEY[roleName] else nil
	if roleKey == nil then
		return false, "badRole"
	end
	if rarityOf(player, roleKey) == "" then
		return false, "nobody"
	end
	dismiss(player, roleKey)
	say(player, `{ROLE_ICON[roleName]} Your {roleName} was let go.`, "Info")
	return true, nil
end

-- ===== the Restorer's work =======================================================================================================

-- The oldest Dirty / InProgress item this staff is allowed to take, or nil. `skipUid` = the one the player is restoring by hand.
function StaffService.PickRestoreItem(player: Player, staffRarity: string): string?
	local bestUid, bestAt = nil, math.huge
	local session = RestorationService.GetSession(player)
	for uid, item in DataService.GetValue(player, "inventory") or {} do
		local def = Items[item.itemId]
		if def and (item.state == "Dirty" or item.state == "InProgress") and StaffRules.canRestore(staffRarity, def.rarity)
			and not (session and session.uid == uid) and not StolenItems.Is(player, uid) then
			local at = tonumber(item.acquiredAt) or 0
			if at < bestAt then
				bestUid, bestAt = uid, at
			end
		end
	end
	return bestUid
end

local function workRestorer(player: Player, now: number)
	local rarity = rarityOf(player, "restorer")
	if rarity == "" then
		return
	end
	local carry = carries[player]
	if carry then
		if now < carry.untilAt then
			return -- still putting the last item on the Ready shelf
		end
		carries[player] = nil
	end
	local job = jobs[player]
	if job == nil then
		local uid = StaffService.PickRestoreItem(player, rarity)
		local item = uid and InventoryService.Get(player, uid)
		if uid and item then
			local seconds = StaffRules.jobSeconds(isNight(player))
			jobs[player] = {
				uid = uid, pickAt = now + Staff.Restorer.PickSeconds, finishAt = now + seconds,
				-- for the NPC (StaffNpcs): start | item | golden | storage slot | pick up after | finish after
				info = table.concat({ workspace:GetServerTimeNow(), item.itemId, tostring(item.golden == true), storageSlotOf(player, uid),
					Staff.Restorer.PickSeconds, seconds }, "|"),
			}
			log(player.Name, "Restorer starts", uid)
		end
		return
	end
	local item = InventoryService.Get(player, job.uid)
	if item == nil or (item.state ~= "Dirty" and item.state ~= "InProgress") then
		jobs[player] = nil -- the player restored or removed it meanwhile
		return
	end
	if now < job.finishAt then
		return
	end
	local def = Items[item.itemId]
	local score = StaffRules.rollScore(rarity, def.rarity, Random.new())
	jobs[player] = nil
	if score == nil then
		return
	end
	local ok, reason, result = RestorationService.FinishForStaff(player, job.uid, score, Staff.Restorer.XpShare)
	if ok and result then
		carries[player] = {
			uid = job.uid, untilAt = now + Staff.Restorer.CarrySeconds,
			info = table.concat({ workspace:GetServerTimeNow(), item.itemId, tostring(item.golden == true), Staff.Restorer.CarrySeconds }, "|"),
		}
		say(player, `🧽 Your {rarity} Restorer finished a {def.name or item.itemId} ({result.stars} star{if result.stars == 1 then "" else "s"}).`, "Good")
		log(player.Name, "Restorer finished", item.itemId, "score", score, "stars", result.stars)
	else
		log(player.Name, "Restorer could not finish:", reason)
	end
end

-- ===== the Merchandiser's work ===================================================================================================

-- The restored item this staff should put on a shelf next, or nil. Never: items marked keep, golden, mutated, not for sale,
-- stolen, or better than the staff's maxRarity (those stay with the player).
function StaffService.PickShelfItem(player: Player, staffRarity: string): string?
	local def = Staff.Merchandiser[staffRarity]
	if def == nil then
		return nil
	end
	-- wishMatch (Legendary): the categories customers in the shop are wishing for and have not been served yet
	local wished: { [string]: boolean } = {}
	if def.wishMatch and CustomerService then
		for _, customer in CustomerService.GetCustomers(player) or {} do
			if customer.uid == nil and type(customer.wish) == "string" then
				wished[customer.wish] = true
			end
		end
	end
	local bestUid, bestKey = nil, nil
	for uid, item in DataService.GetValue(player, "inventory") or {} do
		local itemDef = Items[item.itemId]
		if itemDef and item.state == "Restored" and item.keep ~= true and item.golden ~= true and item.mutation == nil
			and itemDef.sellable ~= false and StaffRules.canList(staffRarity, itemDef.rarity) and not StolenItems.Is(player, uid)
			and not StaffService.IsCarried(player, uid) then
			-- lower key = taken first: oldest, or highest sale price; a wished-for category beats both
			local key = if def.order == "value" then -Formulas.sellPrice(item.itemId, item.stars or 1, false, false) else (tonumber(item.acquiredAt) or 0)
			if wished[itemDef.category] then
				key -= 1e12
			end
			if bestKey == nil or key < bestKey then
				bestUid, bestKey = uid, key
			end
		end
	end
	return bestUid
end

-- Is this shelf spot on the second floor? (the walk is longer, so the trip gets more time)
local function isUpstairs(plot: Instance?, slot: number): boolean
	local slots = plot and plot:FindFirstChild("DisplaySlots")
	local part, floor = slots and slots:FindFirstChild("Slot" .. slot), plot and plot:FindFirstChild("Floor")
	return part ~= nil and floor ~= nil and part.Position.Y - floor.Position.Y > 12
end

-- One refill = a trip: pick the item now, the NPC walks it over, and it goes on the shelf when the trip time is up. The item stays
-- "Restored" until then, so the player can still use, list or keep it: the trip is simply dropped.
local function workMerchandiser(player: Player, now: number)
	local rarity = rarityOf(player, "merchandiser")
	if rarity == "" then
		freeSince[player], trips[player] = nil, nil
		return
	end
	local plot = PlotService.GetPlot(player)
	local trip = trips[player]
	if trip then
		local item = InventoryService.Get(player, trip.uid)
		if item == nil or item.state ~= "Restored" or item.keep == true then
			trips[player] = nil -- the player was faster
			return
		end
		if now < trip.placeAt then
			return
		end
		trips[player], freeSince[player] = nil, nil
		local ok, reason = DisplayService.PlaceDisplay(player, trip.uid, trip.slot)
		if not ok then
			log(player.Name, "Merchandiser could not place", item.itemId, reason) -- e.g. the player filled the spot: try again later
			return
		end
		local def = Items[item.itemId]
		-- display only (StaffNpcs: the Merchandiser NPC points, says a line and a click plays near the shelf)
		if plot then
			plot:SetAttribute("StaffMerchandiserListed", (plot:GetAttribute("StaffMerchandiserListed") or 0) + 1)
		end
		say(player, `🏷️ Your {rarity} Merchandiser put a {def and def.name or item.itemId} on the shelf.`, "Info")
		log(player.Name, "Merchandiser listed", item.itemId, "on slot", trip.slot)
		return
	end
	local slot = DisplayService.FirstFreeSlot(player, "Display")
	if slot == nil then
		freeSince[player] = nil
		return
	end
	if freeSince[player] == nil then
		freeSince[player] = now
		return
	end
	local tripSeconds, delay = StaffRules.refillTimes(rarity, isNight(player), isUpstairs(plot, slot))
	if now - freeSince[player] < delay - tripSeconds then
		return
	end
	local uid = StaffService.PickShelfItem(player, rarity)
	local item = uid and InventoryService.Get(player, uid)
	if uid == nil or item == nil then
		return -- nothing to put out; keep waiting (the wait stays elapsed, so the next restored item goes out at once)
	end
	local pickSeconds = tripSeconds * 0.4
	trips[player] = {
		uid = uid, slot = slot, pickAt = now + pickSeconds, placeAt = now + tripSeconds,
		-- for the NPC (StaffNpcs): start | item | golden | storage slot | display slot | pick up after | place after
		info = table.concat({ workspace:GetServerTimeNow(), item.itemId, tostring(item.golden == true), storageSlotOf(player, uid),
			slot, pickSeconds, tripSeconds }, "|"),
	}
end

-- ===== what everyone sees ========================================================================================================

-- Read-only plot attributes for StaffController's staff NPCs (every client, so visitors see them too). Display only: nothing
-- reads them back on the server. StaffRestorer / StaffMerchandiser = rarity or "", StaffRestorerItem = itemId being restored or "".
-- StaffRestorerJob / StaffRestorerCarry / StaffMerchandiserTrip = what the NPC is walking with right now (the info strings above) or "".
local function setStaffAttributes(plot: Instance, restorer: string, item: string, merchandiser: string)
	plot:SetAttribute("StaffRestorer", restorer)
	plot:SetAttribute("StaffRestorerItem", item)
	plot:SetAttribute("StaffMerchandiser", merchandiser)
end

local function setWalks(plot: Instance, job: string, carry: string, trip: string)
	plot:SetAttribute("StaffRestorerJob", job)
	plot:SetAttribute("StaffRestorerCarry", carry)
	plot:SetAttribute("StaffMerchandiserTrip", trip)
end

local function publish(player: Player)
	local plot = PlotService.GetPlot(player)
	if plot == nil then
		return
	end
	shownOn[player] = plot
	local job = jobs[player]
	local item = job and InventoryService.Get(player, job.uid)
	setStaffAttributes(plot, rarityOf(player, "restorer"), if item then item.itemId else "", rarityOf(player, "merchandiser"))
	local carry, trip = carries[player], trips[player]
	setWalks(plot, if job then job.info else "", if carry then carry.info else "", if trip then trip.info else "")
end

-- ===== the clock =================================================================================================================

local function tickPlayer(player: Player, now: number, step: number)
	for roleName, roleKey in ROLE_KEY do
		if rarityOf(player, roleKey) ~= "" then
			clocks[player] = clocks[player] or {}
			local clock = clocks[player][roleKey]
			if clock == nil then
				clock = DataService.GetValue(player, "staff." .. roleKey .. ".secondsIntoShift") or 0
			end
			clock += step
			clocks[player][roleKey] = clock
			if clock >= Staff.ShiftSeconds then
				endShift(player, roleKey, roleName)
			end
		end
	end
	workRestorer(player, now)
	workMerchandiser(player, now)
	publish(player)
	-- save the shift clock now and then (not every second: that would be a write per player per second)
	if now - (lastSaved[player] or 0) >= Staff.SaveEverySeconds then
		lastSaved[player] = now
		for _, roleKey in ROLE_KEY do
			local clock = clocks[player] and clocks[player][roleKey]
			if clock and rarityOf(player, roleKey) ~= "" then
				DataService.Set(player, "staff." .. roleKey .. ".secondsIntoShift", math.floor(clock))
			end
		end
	end
end

local function saveClocks(player: Player)
	for _, roleKey in ROLE_KEY do
		local clock = clocks[player] and clocks[player][roleKey]
		if clock and rarityOf(player, roleKey) ~= "" then
			DataService.Set(player, "staff." .. roleKey .. ".secondsIntoShift", math.floor(clock))
		end
	end
end

function StaffService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	InventoryService = services.InventoryService
	DisplayService = services.DisplayService
	RestorationService = services.RestorationService
	PlotService = services.PlotService
	CustomerService = services.CustomerService
	StorageShelfService = services.StorageShelfService
end

function StaffService.Start()
	if not Staff.Enabled then
		return
	end
	Remotes.RequestBuyStaff.OnServerEvent:Connect(function(player, slot, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(slot, 1, Staff.StockMax)
		if not RemoteGuard.allow(player, "RequestBuyStaff", 1, valid) then
			return
		end
		local ok, reason = StaffService.Buy(player, slot)
		if not ok then
			local text = ({
				tooPoor = "You can't afford them yet.",
				level = "Your shop level is too low for them.",
				full = `You already have {Staff.MaxOwned} staff. Let some finish their shifts first.`,
				tooFar = "Walk closer to the bench.",
				gone = "They are not here any more.",
			})[reason or ""]
			if text then
				say(player, text, "Info")
			end
		end
	end)
	Remotes.RequestEquipStaff.OnServerEvent:Connect(function(player, id, ...)
		local valid = select("#", ...) == 0 and type(id) == "string" and #id <= 40
		if not RemoteGuard.allow(player, "RequestEquipStaff", 1, valid) then
			return
		end
		local ok, reason = StaffService.Equip(player, id)
		if not ok and reason == "busy" then
			say(player, "Someone is already working in that role. Wait for their shift to end.", "Info")
		end
	end)
	refreshStock(false)
	DataService.OnPlayerReleasing(function(player)
		saveClocks(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		clocks[player], lastSaved[player], jobs[player], freeSince[player] = nil, nil, nil, nil
		carries[player], trips[player] = nil, nil
		local plot = shownOn[player]
		shownOn[player] = nil
		local owner = plot and plot:GetAttribute("OwnerUserId")
		if plot and (owner == nil or owner == player.UserId) then -- not already someone else's (their tick republishes anyway)
			setStaffAttributes(plot, "", "", "")
			setWalks(plot, "", "", "")
			plot:SetAttribute("StaffMerchandiserListed", nil)
		end
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(Staff.TickSeconds)
			local now = os.clock()
			local step = now - last
			last = now
			refreshStock(true)
			for _, player in Players:GetPlayers() do
				if DataService.IsLoaded(player) and PlotService.GetPlot(player) ~= nil then
					local ok, err = pcall(tickPlayer, player, now, step)
					if not ok then
						warn("[StaffService] tick failed:", err)
					end
				end
			end
		end
	end)
	log("Start")
end

return StaffService
