-- StaffService.luau (ServerScriptService.Server.Services.StaffService)
-- Purpose: temporary staff (docs/17). Hire a Restorer or a Merchandiser from today's Hiring Board with CASH; each works 3 shifts
-- (a shift = 30 minutes ONLINE) and leaves. The Restorer finishes dirty items for you (server rolls the score, half XP); the
-- Merchandiser refills empty shelf spots and adds a small share to every sale price. The server decides everything.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: Config.Staff, Shared.StaffRules, DataService, EconomyService,
-- InventoryService, DisplayService, RestorationService, PlotService, CustomerService (read only: wishes for the Legendary
-- Merchandiser). Remotes: RequestHireStaff, RequestFireStaff.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Staff = require(Shared.Config.Staff)
local StaffRules = require(Shared.StaffRules)
local Items = require(Shared.Config.Items)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local StolenItems = require(script.Parent.Parent.Lib.StolenItems)
local Validate = require(script.Parent.Parent.Lib.Validate)

local DEBUG = RunService:IsStudio()

local StaffService = {}

local DataService, EconomyService, InventoryService, DisplayService, RestorationService, PlotService = nil, nil, nil, nil, nil, nil
local CustomerService = nil -- read only: the Legendary Merchandiser looks at what customers in the shop are wishing for

local ROLE_KEY = { Restorer = "restorer", Merchandiser = "merchandiser" }
local ROLE_ICON = { Restorer = "🧽", Merchandiser = "🏷️" }

-- In memory only (a job in progress is not worth saving: the item stays Dirty until the staff finishes it).
local clocks: { [Player]: { [string]: number } } = {} -- seconds into the current shift per role key, since the last save
local lastSaved: { [Player]: number } = {}
local jobs: { [Player]: { uid: string, finishAt: number } } = {} -- the Restorer's current item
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

-- ===== leaving / shifts ==========================================================================================================

local function dismiss(player: Player, roleKey: string)
	DataService.Set(player, "staff." .. roleKey, { rarity = "", shiftsLeft = 0, secondsIntoShift = 0 })
	if clocks[player] then
		clocks[player][roleKey] = nil
	end
	if roleKey == "restorer" then
		jobs[player] = nil
	else
		freeSince[player] = nil
	end
end

local function endShift(player: Player, roleKey: string, roleName: string)
	local left = (DataService.GetValue(player, "staff." .. roleKey .. ".shiftsLeft") or 0) - 1
	local rarity = rarityOf(player, roleKey)
	if left <= 0 then
		dismiss(player, roleKey)
		say(player, `{ROLE_ICON[roleName]} Your {rarity} {roleName} finished their last shift and left. Check the Hiring Board for a new one.`, "Info")
		log(player.Name, roleName, "left")
		return
	end
	DataService.Set(player, "staff." .. roleKey, { rarity = rarity, shiftsLeft = left, secondsIntoShift = 0 })
	clocks[player][roleKey] = 0
	lastSaved[player] = os.clock()
	say(player, `{ROLE_ICON[roleName]} Shift done: your {rarity} {roleName} has {left} shift(s) left.`, "Info")
end

-- Admin / tests: counts the current shift as finished right now.
function StaffService.SkipShift(player: Player, roleName: string): boolean
	local roleKey = ROLE_KEY[roleName]
	if roleKey == nil or rarityOf(player, roleKey) == "" then
		return false
	end
	clocks[player] = clocks[player] or {}
	endShift(player, roleKey, roleName)
	return true
end

-- ===== hiring ====================================================================================================================

-- Gives staff without paying (admin command, tests). Returns ok, reason.
function StaffService.Grant(player: Player, roleName: string, rarity: string): (boolean, string?)
	local roleKey = ROLE_KEY[roleName]
	if roleKey == nil then
		return false, "badRole"
	end
	if not table.find(Staff.Rarities, rarity) then
		return false, "badRarity"
	end
	if not DataService.Set(player, "staff." .. roleKey, { rarity = rarity, shiftsLeft = Staff.ShiftsPerHire, secondsIntoShift = 0 }) then
		return false, "saveFailed"
	end
	clocks[player] = clocks[player] or {}
	clocks[player][roleKey] = 0
	jobs[player] = if roleKey == "restorer" then nil else jobs[player]
	freeSince[player] = if roleKey == "merchandiser" then nil else freeSince[player]
	return true, nil
end

-- Hire the candidate in `slot` of TODAY's board for the price on the card. Reasons: disabled, badSlot, noData, slotTaken, tooPoor, saveFailed.
function StaffService.Hire(player: Player, slot: any, now: number?): (boolean, string?)
	if not Staff.Enabled then
		return false, "disabled"
	end
	if not Validate.isInteger(slot, 1, Staff.BoardSize) then
		return false, "badSlot"
	end
	local level = EconomyService.GetLevel(player)
	if level == nil then
		return false, "noData"
	end
	-- the board is worked out here from the day and the player's level: nothing the client says about price or rarity is used
	local candidate = StaffRules.board(StaffRules.today(now), level)[slot]
	if candidate == nil then
		return false, "badSlot"
	end
	local roleKey = ROLE_KEY[candidate.role]
	if rarityOf(player, roleKey) ~= "" then
		return false, "slotTaken"
	end
	if not EconomyService.Spend(player, candidate.price, "StaffHire", candidate.role .. candidate.rarity) then
		return false, "tooPoor"
	end
	local ok, reason = StaffService.Grant(player, candidate.role, candidate.rarity)
	if not ok then
		EconomyService.AddCash(player, candidate.price, "StaffHireRefund") -- the hire did not save: give the cash back
		return false, reason or "saveFailed"
	end
	say(player, `{ROLE_ICON[candidate.role]} You hired a {candidate.rarity} {candidate.role} for {Staff.ShiftsPerHire} shifts.`, "Good")
	log(player.Name, "hired", candidate.rarity, candidate.role, "for", candidate.price)
	return true, nil
end

-- Let a role go. No refund (docs/17). Reasons: badRole, nobody.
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
	local job = jobs[player]
	if job == nil then
		local uid = StaffService.PickRestoreItem(player, rarity)
		if uid then
			jobs[player] = { uid = uid, finishAt = now + Staff.Restorer.JobSeconds }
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
			and itemDef.sellable ~= false and StaffRules.canList(staffRarity, itemDef.rarity) and not StolenItems.Is(player, uid) then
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

local function workMerchandiser(player: Player, now: number)
	local rarity = rarityOf(player, "merchandiser")
	if rarity == "" then
		freeSince[player] = nil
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
	if now - freeSince[player] < Staff.Merchandiser[rarity].delay then
		return
	end
	local uid = StaffService.PickShelfItem(player, rarity)
	if uid == nil then
		return -- nothing to put out; keep waiting (the delay stays elapsed, so the next restored item goes out at once)
	end
	local item = InventoryService.Get(player, uid)
	local ok = DisplayService.PlaceDisplay(player, uid, slot)
	freeSince[player] = nil
	if ok and item then
		local def = Items[item.itemId]
		-- display only (StaffNpcs: the Merchandiser NPC points, says a line and a click plays near the shelf)
		local plot = PlotService.GetPlot(player)
		if plot then
			plot:SetAttribute("StaffMerchandiserListed", (plot:GetAttribute("StaffMerchandiserListed") or 0) + 1)
		end
		say(player, `🏷️ Your {rarity} Merchandiser put a {def and def.name or item.itemId} on the shelf.`, "Info")
		log(player.Name, "Merchandiser listed", item.itemId, "on slot", slot)
	end
end

-- ===== what everyone sees ========================================================================================================

-- Read-only plot attributes for StaffController's staff NPCs (every client, so visitors see them too). Display only: nothing
-- reads them back on the server. StaffRestorer / StaffMerchandiser = rarity or "", StaffRestorerItem = itemId being restored or "".
local function setStaffAttributes(plot: Instance, restorer: string, item: string, merchandiser: string)
	plot:SetAttribute("StaffRestorer", restorer)
	plot:SetAttribute("StaffRestorerItem", item)
	plot:SetAttribute("StaffMerchandiser", merchandiser)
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
end

function StaffService.Start()
	if not Staff.Enabled then
		return
	end
	Remotes.RequestHireStaff.OnServerEvent:Connect(function(player, slot, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(slot, 1, Staff.BoardSize)
		if not RemoteGuard.allow(player, "RequestHireStaff", 1, valid) then
			return
		end
		local ok, reason = StaffService.Hire(player, slot)
		if not ok then
			local text = ({
				tooPoor = "You can't afford that hire yet.",
				slotTaken = "You already have someone in that role. Let them go first.",
			})[reason or ""]
			if text then
				say(player, text, "Info")
			end
		end
	end)
	Remotes.RequestFireStaff.OnServerEvent:Connect(function(player, role, ...)
		local valid = select("#", ...) == 0 and (role == "Restorer" or role == "Merchandiser")
		if RemoteGuard.allow(player, "RequestFireStaff", 1, valid) then
			StaffService.Fire(player, role)
		end
	end)
	DataService.OnPlayerReleasing(function(player)
		saveClocks(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		clocks[player], lastSaved[player], jobs[player], freeSince[player] = nil, nil, nil, nil
		local plot = shownOn[player]
		shownOn[player] = nil
		local owner = plot and plot:GetAttribute("OwnerUserId")
		if plot and (owner == nil or owner == player.UserId) then -- not already someone else's (their tick republishes anyway)
			setStaffAttributes(plot, "", "", "")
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
