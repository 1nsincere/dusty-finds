-- DisplayService.luau (ServerScriptService.Server.Services.DisplayService)
-- Purpose: the SERVER rules for shelves and exhibit pedestals (docs/01 B9/B10, docs/03 §6): put a Restored item on a
-- display slot (for sale) or an exhibit slot (kept, gives rating points), take it off again, and let customers
-- reserve a Displayed item so it can't be removed while they walk to the counter.
-- Owner: Dev 1 (Ace) for these server rules (agreed with Sean so only one person edits this file); Dev 3 (Sean) draws
-- the shelves and the Inventory buttons on the client. Depends on: DataService, InventoryService, PlotService, Shared.Config.
-- The item itself is the single source of truth: state "Displayed"/"Exhibited" + `slot` number, plus `keep` = true on a
-- shelf item the owner shows off but does not sell (Ace 2026-12-09).
-- Visitors can't see another player's data, so every slot Part also gets attributes ItemId (string), Golden (bool) and
-- Stars (number) while it holds an item; they are removed when it is empty (see SyncSlots).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Robber = require(ReplicatedStorage.Shared.Config.Robber) -- Post.Where: where the Tanod post is, for the "stolen" message
local Items = require(ReplicatedStorage.Shared.Config.Items) -- sellable = false (the story lantern) never goes on a sale shelf

local DisplayService = {}
local StolenItems = require(script.Parent.Parent.Lib.StolenItems) -- WP8: a stolen item cannot go back on display
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("DisplayService", DEBUG)

local DataService, InventoryService, PlotService = nil, nil, nil
local CustomerService = nil

-- kind -> where the slots live in the plot, the part name prefix, and the item state used
local KINDS = {
	Display = { folder = "DisplaySlots", prefix = "Slot", state = "Displayed" },
	Exhibit = { folder = "ExhibitSlots", prefix = "Exhibit", state = "Exhibited" },
}
local MAX_SLOT_INDEX = 64 -- same bound as InventoryService's `slot` field

-- Customers who are walking to an item: [Player][uid] = customerId. In memory only (a reservation never needs saving).
local reservations: { [any]: { [string]: any } } = {}

-- The slot Part for (kind, index) in this player's plot, or nil.
local function slotPart(player: any, kind: string, slotIndex: number): Instance?
	local plot = PlotService.GetPlot(player)
	local info = KINDS[kind]
	local folder = plot and info and plot:FindFirstChild(info.folder)
	return folder and folder:FindFirstChild(info.prefix .. slotIndex)
end

-- The uid and item sitting in a slot, or nil.
local function occupant(player: any, kind: string, slotIndex: number): (string?, { [string]: any }?)
	local inventory = DataService.GetValue(player, "inventory") or {}
	for uid, item in inventory do
		if item.state == KINDS[kind].state and item.slot == slotIndex then
			return uid, item
		end
	end
	return nil, nil
end

-- A reservation only counts while the item is still on a shelf (a sold item can't stay reserved).
local function isReserved(player: any, uid: string): boolean
	local mine = reservations[player]
	if mine == nil or mine[uid] == nil then
		return false
	end
	local item = InventoryService.Get(player, uid)
	if item == nil or item.state ~= "Displayed" then
		mine[uid] = nil
		return false
	end
	return true
end

-- Makes every slot Part of this player's plot show what it holds: attributes ItemId / Golden / Stars while an item is
-- there, removed when empty. Safe to call any time (it rebuilds from the saved items). The client uses these so that
-- VISITORS can see someone else's shelves. Also called by InventoryService after a customer sale.
function DisplayService.SyncSlots(player: any)
	local plot = PlotService.GetPlot(player)
	if plot == nil then
		return
	end
	for kind, info in KINDS do
		local folder = plot:FindFirstChild(info.folder)
		if folder then
			for _, part in folder:GetChildren() do
				local index = part:GetAttribute("SlotIndex")
				-- a spot that is CLOSED (Enabled is exactly false: the second-floor pedestals were removed on 2026-11-26) can not
				-- hold an item: it goes back to the inventory (kept if the inventory is full, and tried again next time)
				if type(index) == "number" and part:GetAttribute("Enabled") == false then
					local uid = occupant(player, kind, index)
					if uid ~= nil and not isReserved(player, uid) and InventoryService.Update(player, uid, { state = "Restored" }) then
						InventoryService.ClearField(player, uid, "slot")
						log.info(`{kind} slot {index} is closed: item {uid} went back to the inventory`)
					end
				end
				local item, uid = nil, nil
				if type(index) == "number" then
					local foundUid, found = occupant(player, kind, index)
					uid, item = foundUid, found
				end
				part:SetAttribute("Reserved", if uid ~= nil and isReserved(player, uid) then true else nil)
				-- (not `a and b or nil`: that would turn Golden = false into nil)
				part:SetAttribute("ItemId", if item then item.itemId else nil)
				part:SetAttribute("Golden", if item then item.golden == true else nil)
				part:SetAttribute("Keep", if item and item.keep == true then true else nil)
				part:SetAttribute("Stars", if item then item.stars else nil)
				part:SetAttribute("Mutation", if item then item.mutation else nil) -- Don Kritiko (Config/Mutations): its effect on the slot
			end
		end
	end
end

-- Shared by PlaceDisplay and PlaceExhibit.
-- Reasons: badKind, badSlot, noPlot, slotLocked, noItem, notRestored, slotTaken, saveFailed.
local function place(player: any, kind: string, uid: any, slotIndex: any): (boolean, string?)
	if KINDS[kind] == nil then
		return false, "badKind"
	end
	if not Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX) then
		return false, "badSlot"
	end
	if type(uid) ~= "string" then
		return false, "noItem"
	end
	if PlotService.GetPlot(player) == nil then
		return false, "noPlot"
	end
	local part = slotPart(player, kind, slotIndex)
	if part == nil then
		return false, "badSlot"
	end
	if part:GetAttribute("Enabled") ~= true then
		return false, "slotLocked"
	end
	local item = InventoryService.Get(player, uid)
	if item == nil then
		return false, "noItem"
	end
	if item.state ~= "Restored" then
		return false, "notRestored"
	end
	if kind == "Display" and Items[item.itemId] and Items[item.itemId].sellable == false then
		return false, "notSellable" -- the story lantern (docs/24) can be an exhibit, never for sale
	end
	if StolenItems.Is(player, uid) then
		return false, "stolen" -- taken by a robber: reclaim it at the Tanod post first (RobberService)
	end
	if occupant(player, kind, slotIndex) ~= nil then
		return false, "slotTaken"
	end
	local ok = InventoryService.Update(player, uid, { state = KINDS[kind].state, slot = slotIndex })
	if not ok then
		return false, "saveFailed"
	end
	log.info(`{kind} slot {slotIndex} <- {item.itemId}`)
	DisplayService.SyncSlots(player)
	Analytics.Step(player, Analytics.STEP.DisplayedItem)
	return true, nil
end

-- Puts a Restored item on a shelf where customers can buy it. Returns ok, reason.
function DisplayService.PlaceDisplay(player: any, uid: any, slotIndex: any): (boolean, string?)
	return place(player, "Display", uid, slotIndex)
end

-- Puts a Restored item on an exhibit pedestal: kept, gives shop rating points, can't be sold by customers.
function DisplayService.PlaceExhibit(player: any, uid: any, slotIndex: any): (boolean, string?)
	return place(player, "Exhibit", uid, slotIndex)
end

-- Takes whatever is in a slot back to the inventory (state Restored). Returns ok, reason, uid.
-- Reasons: badKind, badSlot, empty, reserved (a customer is coming for it), full (no inventory room), saveFailed.
function DisplayService.RemoveFromSlot(player: any, kind: any, slotIndex: any): (boolean, string?, string?)
	if type(kind) ~= "string" or KINDS[kind] == nil then
		return false, "badKind", nil
	end
	if not Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX) then
		return false, "badSlot", nil
	end
	local uid = occupant(player, kind, slotIndex)
	if uid == nil then
		return false, "empty", nil
	end
	if isReserved(player, uid) then
		return false, "reserved", nil
	end
	local ok, reason = InventoryService.Update(player, uid, { state = "Restored" })
	if not ok then
		return false, if reason == "full" then "full" else "saveFailed", nil
	end
	InventoryService.ClearField(player, uid, "slot") -- not needed for correctness, keeps the item tidy
	DisplayService.SyncSlots(player)
	log.info(`{kind} slot {slotIndex} emptied`)
	return true, nil, uid
end

-- Shelf item: keep = true shows it off without selling it. Reasons: badSlot, empty, reserved, saveFailed.
function DisplayService.SetKeep(player: any, slotIndex: any, keep: any): (boolean, string?)
	if not Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX) or type(keep) ~= "boolean" then
		return false, "badSlot"
	end
	local uid = occupant(player, "Display", slotIndex)
	if uid == nil then
		return false, "empty"
	end
	if keep and isReserved(player, uid) then
		return false, "reserved"
	end
	if not DataService.Set(player, "inventory." .. uid .. ".keep", if keep then true else nil) then
		return false, "saveFailed"
	end
	DisplayService.SyncSlots(player)
	return true, nil
end

-- Is the item on display slot `slotIndex` reserved by a customer? (LayoutService: that shelf may not be moved now.)
function DisplayService.IsReservedAt(player: any, slotIndex: number): boolean
	local uid = occupant(player, "Display", slotIndex)
	return uid ~= nil and isReserved(player, uid)
end

-- For CustomerService: everything for sale right now that no customer has reserved, sorted by slot.
-- Each entry: { uid, slot, itemId, stars, golden }.
function DisplayService.GetAvailable(player: any): { { [string]: any } }
	local list = {}
	local inventory = DataService.GetValue(player, "inventory") or {}
	for uid, item in inventory do
		if item.state == "Displayed" and item.keep ~= true and type(item.slot) == "number" and not isReserved(player, uid) then
			table.insert(list, { uid = uid, slot = item.slot, itemId = item.itemId, stars = item.stars, golden = item.golden })
		end
	end
	table.sort(list, function(a, b)
		return a.slot < b.slot
	end)
	return list
end

-- Shelf items the owner keeps: shoppers may look at them. Same entry shape as GetAvailable.
function DisplayService.GetKept(player: any): { { [string]: any } }
	local list = {}
	for uid, item in DataService.GetValue(player, "inventory") or {} do
		if item.state == "Displayed" and item.keep == true and type(item.slot) == "number" then
			table.insert(list, { uid = uid, slot = item.slot, itemId = item.itemId, stars = item.stars, golden = item.golden })
		end
	end
	return list
end

-- For CustomerService: a customer claims an item. One customer per item. Returns true if it worked.
function DisplayService.Reserve(player: any, uid: any, customerId: any): boolean
	if type(uid) ~= "string" or customerId == nil then
		return false
	end
	local item = InventoryService.Get(player, uid)
	if item == nil or item.state ~= "Displayed" or item.keep == true or isReserved(player, uid) then
		return false
	end
	reservations[player] = reservations[player] or {}
	reservations[player][uid] = customerId
	DisplayService.SyncSlots(player) -- the slot's Reserved attribute
	return true
end

-- For CustomerService: the customer left without buying, or the sale is done (CompleteSale removes the item).
function DisplayService.Release(player: any, uid: any, customerId: any?)
	local mine = reservations[player]
	if mine == nil or type(uid) ~= "string" then
		return
	end
	if customerId == nil or mine[uid] == customerId then
		mine[uid] = nil
		DisplayService.SyncSlots(player)
	end
end

-- Remote handlers --------------------------------------------------------------------------------------------------

local MESSAGES = {
	notRestored = "Only restored items can go on display.",
	stolen = "That item was taken. Get it back at the Tanod post " .. Robber.Post.Where .. ".",
	slotTaken = "That spot is already used.",
	slotLocked = "That spot isn't unlocked yet. Buy more shelves in the shop.",
	noFreeSlot = "Every spot is full. Buy more in Upgrades, or take an item back first.",
	notInShop = "Go inside your shop to do that.",
	reserved = "A customer is looking at that item right now.",
	atTill = "You're already serving that customer. Finish the sale first.",
	full = "Your inventory is full. Sell something first.",
}

local function tell(player: Player, reason: string?)
	local text = reason and MESSAGES[reason]
	if text then
		Remotes.Notify:FireClient(player, "Info", text)
	end
end

-- The player must be standing near the slot they are using (same distance as the counter and the door).
local function nearSlot(player: Player, kind: string, slotIndex: number): boolean
	local part = slotPart(player, kind, slotIndex)
	return part ~= nil and part:IsA("BasePart") and Validate.withinDistance(player, part, Economy.InteractMaxStuds)
end

-- Is the player standing anywhere inside their own shop (the plot's box, a little padding, any floor)? The Inventory's
-- "Put on shelf" / "Take back" buttons work from here (2026-12-04): no walking up to a crowded shelf, where the nearest
-- full slot's prompt used to steal the E press.
local SHOP_PADDING = 4
local function inMyShop(player: Player): boolean
	local plot = PlotService.GetPlot(player)
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if plot == nil or body == nil or not body:IsA("BasePart") then
		return false
	end
	local cf, size = plot:GetBoundingBox()
	local here = cf:PointToObjectSpace(body.Position)
	local half = size / 2 + Vector3.one * SHOP_PADDING
	return math.abs(here.X) <= half.X and math.abs(here.Y) <= half.Y and math.abs(here.Z) <= half.Z
end

-- The lowest-numbered unlocked, empty slot of this kind in the player's shop, or nil.
function DisplayService.FirstFreeSlot(player: any, kind: string): number?
	local plot = PlotService.GetPlot(player)
	local info = KINDS[kind]
	local folder = plot and info and plot:FindFirstChild(info.folder)
	if folder == nil then
		return nil
	end
	local taken = {}
	for _, item in DataService.GetValue(player, "inventory") or {} do
		if item.state == info.state and type(item.slot) == "number" then
			taken[item.slot] = true
		end
	end
	for index = 1, MAX_SLOT_INDEX do
		local part = folder:FindFirstChild(info.prefix .. index)
		if part and part:GetAttribute("Enabled") == true and not taken[index] then
			return index
		end
	end
	return nil
end

-- slotIndex nil = "any free spot" (from the Inventory, needs the player inside their shop); a number = that slot (near it,
-- or anywhere in the shop). Returns the slot to use, or nil + the reason to tell the player.
local function resolvePlace(player: Player, kind: string, slotIndex: any): (number?, string?)
	if slotIndex == nil then
		if not inMyShop(player) then
			return nil, "notInShop"
		end
		local free = DisplayService.FirstFreeSlot(player, kind)
		if free == nil then
			return nil, "noFreeSlot"
		end
		return free, nil
	end
	if not Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX) then
		return nil, nil
	end
	if not (nearSlot(player, kind, slotIndex) or inMyShop(player)) then
		return nil, "notInShop"
	end
	return slotIndex, nil
end

function DisplayService.Init(services)
	DataService = services.DataService
	InventoryService = services.InventoryService
	PlotService = services.PlotService
	CustomerService = services.CustomerService -- nil in tests that do not need it
	log.info("Init")
end

function DisplayService.Start()
	Remotes.RequestPlaceDisplay.OnServerEvent:Connect(function(player, uid, slotIndex, ...)
		local valid = select("#", ...) == 0 and RemoteGuard.isUid(uid) and (slotIndex == nil or Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX))
		if not RemoteGuard.allow(player, "RequestPlaceDisplay", 4, valid) then
			return
		end
		local slot, why = resolvePlace(player, "Display", slotIndex)
		if slot == nil then
			tell(player, why)
			return
		end
		local _, reason = DisplayService.PlaceDisplay(player, uid, slot)
		tell(player, reason)
	end)

	Remotes.RequestPlaceExhibit.OnServerEvent:Connect(function(player, uid, slotIndex, ...)
		local valid = select("#", ...) == 0 and RemoteGuard.isUid(uid) and (slotIndex == nil or Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX))
		if not RemoteGuard.allow(player, "RequestPlaceExhibit", 4, valid) then
			return
		end
		local slot, why = resolvePlace(player, "Exhibit", slotIndex)
		if slot == nil then
			tell(player, why)
			return
		end
		local _, reason = DisplayService.PlaceExhibit(player, uid, slot)
		tell(player, reason)
	end)

	Remotes.RequestRemoveFromSlot.OnServerEvent:Connect(function(player, kind, slotIndex, ...)
		local valid = select("#", ...) == 0 and type(kind) == "string" and KINDS[kind] ~= nil and Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX)
		if not RemoteGuard.allow(player, "RequestRemoveFromSlot", 4, valid) then
			return
		end
		if not (nearSlot(player, kind, slotIndex) or inMyShop(player)) then
			tell(player, "notInShop")
			return
		end
		local _, reason = DisplayService.RemoveFromSlot(player, kind, slotIndex)
		tell(player, reason)
	end)

	Remotes.RequestSetKeep.OnServerEvent:Connect(function(player, slotIndex, keep, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX) and type(keep) == "boolean"
		if not RemoteGuard.allow(player, "RequestSetKeep", 4, valid) then
			return
		end
		if not (nearSlot(player, "Display", slotIndex) or inMyShop(player)) then
			tell(player, "notInShop")
			return
		end
		local ok, reason = DisplayService.SetKeep(player, slotIndex, keep)
		if not ok then
			tell(player, reason)
			return
		end
		Remotes.Notify:FireClient(player, "Good", if keep then "🔒 Kept: shown off, never sold." else "🏷️ For sale again.")
		if keep and #DisplayService.GetAvailable(player) == 0 then
			Remotes.Notify:FireClient(player, "Info", "Nothing is for sale now, so no customers will come.")
		end
	end)

	Remotes.RequestDeclineCustomer.OnServerEvent:Connect(function(player, slotIndex, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(slotIndex, 1, MAX_SLOT_INDEX)
		if not RemoteGuard.allow(player, "RequestDeclineCustomer", 2, valid) or not CustomerService then
			return
		end
		if not (nearSlot(player, "Display", slotIndex) or inMyShop(player)) then
			tell(player, "notInShop")
			return
		end
		local uid = occupant(player, "Display", slotIndex)
		if uid == nil then
			return
		end
		if isReserved(player, uid) and not CustomerService.Decline(player, reservations[player][uid]) then
			tell(player, "atTill")
			return
		end
		local _, reason = DisplayService.RemoveFromSlot(player, "Display", slotIndex)
		tell(player, reason)
	end)

	-- Their plot is assigned by PlotService in its own OnPlayerLoaded callback (registered earlier), so it exists now.
	DataService.OnPlayerLoaded(function(player)
		DisplayService.SyncSlots(player)
	end)
	DataService.OnPlayerReleasing(function(player)
		reservations[player] = nil
	end)
	log.info("Start")
end

return DisplayService
