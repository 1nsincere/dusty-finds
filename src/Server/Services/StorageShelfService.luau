-- StorageShelfService.luau (ServerScriptService.Server.Services.StorageShelfService)
-- Purpose: the storage room shelves, in two halves (2026-12-12). "To restore" (slots 1-8, annex 25-32) shows the owner's
-- UNRESTORED items (Dirty / InProgress); "Ready to sell" (slots 9-16, annex 17-24) shows RESTORED items that are not on a
-- shelf or pedestal yet. Rarest first. An item a staff NPC is carrying (StaffService.IsCarried) is left off. It only writes
-- attributes (same idea as DisplayService.SyncSlots): ItemId + Golden on each slot part, Ready on the "Ready to sell" slots,
-- and More / MoreReady (how many did not fit) on the StorageShelves folder. StorageShelfController draws the item models for every player.
-- Read-only on data: it never changes the inventory. No remotes.
-- Also shows the Storage Racks upgrade IN the room (2026-12-06): it clones ServerStorage.StorageRackLevels.LevelN (props
-- only, plot-local, origin = Plot.Floor centre) into Plot.StorageRacks: Level0 (messy boxes) only at level 0, Level1..N
-- once bought, and BigStorage (gold cabinet) with the Big Storage Room pass. Everyone on the server sees them.
-- And the Stockroom Annex (2026-12-06): Plot.StorageRoom.Annex (walls, arch frame, 2 shelf units, light) stands in the
-- Back Room behind the storage room, hidden. When the owner owns the Back Room it is shown (each part's look is kept in
-- its ShownTransparency / ShownCollide attributes), WallBackGate (the plug in the archway) is hidden, and the annex
-- slots (StorageShelves slots with attribute Annex = true, 17..32) are used too: 16 -> 32 items on the shelves.
-- Owner: Dev 3 (Sean). Depends on: DataService.GetValue, PlotService.GetPlot, RestorationService.GetSession (the item
-- on the bench right now is not shown twice), Shared.Config (Items, Rarities), Workspace.Plots.PlotN.StorageShelves,
-- ServerStorage.StorageRackLevels (Studio-built models).
-- Why a 0.5 s check instead of an event: the server has no "inventory changed" signal and this needs none; it only
-- writes when something actually changed, and 6 players x ~40 items is tiny.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)

local StorageShelfService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("StorageShelfService", DEBUG)

local CHECK_EVERY = 0.5 -- seconds
local TO_RESTORE = { Dirty = true, InProgress = true }
local READY = { Restored = true }

local DataService, PlotService, RestorationService, StaffService = nil, nil, nil, nil
local slotOf: { [Player]: { [string]: number } } = {} -- uid -> the slot that shows it (the staff NPCs walk there)
local lastPlot: { [Player]: Instance } = {} -- remembered so the shelves can be cleared after the player has left
local lastKey: { [Player]: string } = {} -- what we wrote last time, to skip identical writes
local lastRacks: { [Player]: string } = {} -- which rack models are in the room now, to skip identical rebuilds

local RACKS_FOLDER = "StorageRacks" -- Plot.<this>: the cloned rack models live here (never inside StorageRoom)
local ANNEX_UPGRADE = "BackRoom" -- Config.Upgrades id: owning it opens the Stockroom Annex

-- Pure rule (tested by Tests/StorageShelfCheck): does this owner get the Stockroom Annex?
function StorageShelfService.AnnexOpen(upgrades: any): boolean
	return type(upgrades) == "table" and type(upgrades[ANNEX_UPGRADE]) == "number" and upgrades[ANNEX_UPGRADE] >= 1
end

-- Pure rule (tested by Tests/StorageShelfCheck): which rack models a shop shows.
-- level = the Storage Racks upgrade level (0 = not bought), bigStorage = owns the Big Storage Room pass,
-- annexOpen = owns the Back Room: the level 4 pallet + hand truck then stand in the annex (Level4Annex) instead of the
-- room's back-right corner (Level4), so the storage room floor stays clear.
function StorageShelfService.RackModels(level: number?, bigStorage: boolean?, annexOpen: boolean?): { string }
	local n = if type(level) == "number" then math.clamp(math.floor(level), 0, 5) else 0
	local names = {}
	if n == 0 then
		table.insert(names, "Level0")
	end
	for i = 1, n do
		table.insert(names, if i == 4 and annexOpen == true then "Level4Annex" else "Level" .. i)
	end
	if bigStorage == true then
		table.insert(names, "BigStorage")
	end
	return names
end

-- Pure rule (tested by Tests/StorageShelfCheck): is this slot on the "Ready to sell" half?
function StorageShelfService.IsReadySlot(index: number): boolean
	return index >= 9 and index <= 24
end

-- The storage slot that shows this item right now, or nil.
function StorageShelfService.SlotOf(player: Player, uid: string): number?
	local map = slotOf[player]
	return map and map[uid]
end

-- Pure rule (tested by Tests/StorageShelfCheck): which items go on one half of the shelves, in slot order.
-- inventory = { [uid] = item }, skip = a uid (the item on the bench), or a function(uid) -> true to leave it off, or nil,
-- slotCount = how many slots there are, states = which item states belong here (nil = the "To restore" ones).
-- Returns a list of { uid, itemId, golden } (rarest first; ties: golden first, then name, then uid so the order is
-- stable and items don't jump around), and how many did not fit.
function StorageShelfService.Pick(inventory: { [string]: any }?, skip: any, slotCount: number, states: { [string]: boolean }?): ({ { [string]: any } }, number)
	local list = {}
	local wanted = states or TO_RESTORE
	for uid, item in (inventory or {}) do
		if type(item) == "table" and wanted[item.state] and Items[item.itemId]
			and not (if type(skip) == "function" then skip(uid) else uid == skip) then
			local rarity = Rarities[Items[item.itemId].rarity]
			table.insert(list, { uid = uid, itemId = item.itemId, golden = item.golden == true, rank = rarity and rarity.index or 0 })
		end
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then
			return a.rank > b.rank
		end
		if a.golden ~= b.golden then
			return a.golden
		end
		if a.itemId ~= b.itemId then
			return a.itemId < b.itemId
		end
		return a.uid < b.uid
	end)
	local shown = {}
	for i = 1, math.min(slotCount, #list) do
		shown[i] = list[i]
	end
	return shown, math.max(0, #list - slotCount)
end

-- withAnnex = false leaves out the annex slots (they stand in a hidden room). Indexes stay 1..n with no gaps because the
-- annex slots are numbered after the room's own (17..32 after 1..16).
local function slotsOf(plot: Instance, withAnnex: boolean): { BasePart }
	local folder = plot:FindFirstChild("StorageShelves")
	local slots = {}
	for _, s in (folder and folder:GetChildren() or {}) do
		local index = s:GetAttribute("SlotIndex")
		if s:IsA("BasePart") and type(index) == "number" and (withAnnex or s:GetAttribute("Annex") ~= true) then
			slots[index] = s
		end
	end
	return slots
end

-- Shows or hides the Stockroom Annex of one plot. Only writes when it changes (StorageRoom attribute AnnexOpen).
local function setAnnex(plot: Instance, open: boolean)
	local room = plot:FindFirstChild("StorageRoom")
	local annex = room and room:FindFirstChild("Annex")
	if annex == nil or room:GetAttribute("AnnexOpen") == open then
		return
	end
	room:SetAttribute("AnnexOpen", open)
	for _, d in annex:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = if open then (d:GetAttribute("ShownTransparency") or 0) else 1
			d.CanCollide = open and d:GetAttribute("ShownCollide") == true
		elseif d:IsA("Light") or d:IsA("SurfaceGui") then
			d.Enabled = open
		end
	end
	local gate = room:FindFirstChild("WallBackGate")
	if gate and gate:IsA("BasePart") then
		gate.Transparency = if open then 1 else 0
		gate.CanCollide = not open
		gate.CanQuery = not open -- the restore camera and clicks go straight through the open archway
	end
end

local function clearPlot(plot: Instance)
	setAnnex(plot, false)
	for _, slot in slotsOf(plot, true) do
		slot:SetAttribute("ItemId", nil)
		slot:SetAttribute("Golden", nil)
	end
	local folder = plot:FindFirstChild("StorageShelves")
	if folder then
		folder:SetAttribute("More", nil)
		folder:SetAttribute("MoreReady", nil)
	end
	local racks = plot:FindFirstChild(RACKS_FOLDER)
	if racks then
		racks:Destroy()
	end
end

-- Puts the right rack models in the owner's storage room (only rebuilds when the level or the pass changed).
local function syncRacks(player: Player, plot: Instance)
	local upgrades = DataService.GetValue(player, "upgrades")
	local entitlements = DataService.GetValue(player, "entitlements")
	if type(upgrades) ~= "table" then
		return -- data not loaded yet
	end
	local names = StorageShelfService.RackModels(upgrades.StorageRacks, type(entitlements) == "table" and entitlements.BigStorage == true,
		StorageShelfService.AnnexOpen(upgrades))
	local key = table.concat(names, ",")
	if key == lastRacks[player] then
		return
	end
	local templates = ServerStorage:FindFirstChild("StorageRackLevels")
	local floor = plot:FindFirstChild("Floor")
	if templates == nil or floor == nil or not floor:IsA("BasePart") then
		if lastRacks[player] == nil then
			log.warn("no ServerStorage.StorageRackLevels or Plot.Floor: the Storage Racks props are not shown")
		end
		lastRacks[player] = key
		return
	end
	lastRacks[player] = key
	local old = plot:FindFirstChild(RACKS_FOLDER)
	if old then
		old:Destroy()
	end
	local holder = Instance.new("Model")
	holder.Name = RACKS_FOLDER
	for _, name in names do
		local template = templates:FindFirstChild(name)
		if template and template:IsA("Model") then
			local copy = template:Clone()
			copy:PivotTo(floor.CFrame) -- templates are plot-local with their pivot at the origin
			copy.Parent = holder
		else
			log.warn("missing ServerStorage.StorageRackLevels." .. name)
		end
	end
	holder.Parent = plot
	log.info(`{player.Name}: storage room shows {key}`)
end

local function sync(player: Player)
	local plot = PlotService.GetPlot(player)
	if plot == nil then
		return
	end
	if lastPlot[player] and lastPlot[player] ~= plot then
		clearPlot(lastPlot[player]) -- moved to another plot (should not happen, but never leave stale items behind)
		lastKey[player] = nil
		lastRacks[player] = nil
	end
	lastPlot[player] = plot
	syncRacks(player, plot)
	local upgrades = DataService.GetValue(player, "upgrades")
	if type(upgrades) ~= "table" then
		return -- data not loaded yet
	end
	local annexOpen = StorageShelfService.AnnexOpen(upgrades)
	setAnnex(plot, annexOpen)
	local slots = slotsOf(plot, annexOpen)
	local session = RestorationService and RestorationService.GetSession(player)
	local restoreSlots, readySlots = {}, {}
	for index in slots do -- every slot once, lowest number first
		table.insert(if StorageShelfService.IsReadySlot(index) then readySlots else restoreSlots, index)
	end
	table.sort(restoreSlots)
	table.sort(readySlots)
	local inventory = DataService.GetValue(player, "inventory")
	local function carried(uid: string): boolean
		return StaffService ~= nil and StaffService.IsCarried(player, uid)
	end
	local dirty, more = StorageShelfService.Pick(inventory, function(uid)
		return (session ~= nil and uid == session.uid) or carried(uid)
	end, #restoreSlots)
	local ready, moreReady = StorageShelfService.Pick(inventory, carried, #readySlots, READY)
	local entries, uidSlots, parts = {}, {}, {}
	for _, half in { { dirty, restoreSlots }, { ready, readySlots } } do
		for i, entry in half[1] do
			local index = half[2][i]
			entries[index] = entry
			uidSlots[entry.uid] = index
			table.insert(parts, index .. ":" .. entry.uid .. (if entry.golden then "*" else ""))
		end
	end
	local key = table.concat(parts, ",") .. "|" .. more .. "|" .. moreReady .. "|" .. tostring(annexOpen)
	if key == lastKey[player] then
		return
	end
	lastKey[player] = key
	slotOf[player] = uidSlots
	if not annexOpen then
		for _, slot in slotsOf(plot, true) do -- an annex slot that was filled before must not keep its item
			if slot:GetAttribute("Annex") == true then
				slot:SetAttribute("ItemId", nil)
				slot:SetAttribute("Golden", nil)
			end
		end
	end
	for index, slot in slots do
		local entry = entries[index]
		slot:SetAttribute("ItemId", entry and entry.itemId or nil)
		slot:SetAttribute("Golden", if entry then entry.golden else nil)
	end
	plot.StorageShelves:SetAttribute("More", if more > 0 then more else nil)
	plot.StorageShelves:SetAttribute("MoreReady", if moreReady > 0 then moreReady else nil)
	log.info(`{player.Name}: {#dirty} to restore (+{more}), {#ready} ready to sell (+{moreReady}) on the storage shelves`)
end

local function forget(player: Player)
	local plot = lastPlot[player]
	if plot then
		clearPlot(plot)
	end
	lastPlot[player] = nil
	lastKey[player] = nil
	lastRacks[player] = nil
	slotOf[player] = nil
end

function StorageShelfService.Init(services)
	DataService = services.DataService
	PlotService = services.PlotService
	RestorationService = services.RestorationService
	StaffService = services.StaffService -- nil in tests that only pass the services they need
	log.info("Init")
end

function StorageShelfService.Start()
	-- every plot starts empty (no stale attributes from an earlier test in Studio)
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		clearPlot(plot)
		for index, slot in slotsOf(plot, true) do -- tells the client which half a slot is on (clean or dirty model)
			slot:SetAttribute("Ready", if StorageShelfService.IsReadySlot(index) then true else nil)
		end
	end
	Players.PlayerRemoving:Connect(forget)
	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(sync, player)
				if not ok then
					log.warn("sync failed for", player.Name, err)
				end
			end
		end
	end)
	log.info("Start")
end

return StorageShelfService
