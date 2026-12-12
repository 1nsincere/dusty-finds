-- StorageShelfCheck.luau (ServerScriptService.Server.Tests.StorageShelfCheck)
-- Purpose: tests StorageShelfService.Pick, the rule for which unrestored items go on the storage room shelves:
-- only Dirty / InProgress, rarest first, golden before plain, stable order, the bench item skipped, "+N more" count.
-- Pure: fake inventories, no players, never touches a profile.
-- Owner: Dev 3 (Sean). Depends on: Services.StorageShelfService (Pick), Shared.Config (Items, Rarities).
-- Run in the Studio command bar while Playing (Server): require(game.ServerScriptService.Server.Tests.StorageShelfCheck).run()
-- Also part of DevTools testAll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StorageShelfCheck = {}

function StorageShelfCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local Items = require(ReplicatedStorage.Shared.Config.Items)
	local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
	local Pick = require(script.Parent.Parent.Services.StorageShelfService).Pick

	-- find real item ids by rarity so the test follows Config
	local byRarity = {}
	for id, def in Items do
		byRarity[def.rarity] = byRarity[def.rarity] or {}
		table.insert(byRarity[def.rarity], id)
	end
	for _, list in byRarity do
		table.sort(list)
	end
	local common, rare, legendary = byRarity.Common[1], byRarity.Rare[1], byRarity.Legendary[1]
	check("Config has Common, Rare and Legendary items", common ~= nil and rare ~= nil and legendary ~= nil)

	local inv = {
		a = { itemId = common, state = "Dirty" },
		b = { itemId = rare, state = "InProgress" },
		c = { itemId = legendary, state = "Dirty" },
		d = { itemId = common, state = "Restored", stars = 3 },
		e = { itemId = common, state = "Displayed", stars = 2 },
		f = { itemId = common, state = "Unopened" },
		g = { itemId = common, state = "Dirty", golden = true },
	}
	local shown, more = Pick(inv, nil, 16)
	local uids = {}
	for _, s in shown do
		table.insert(uids, s.uid)
	end
	check("only Dirty and InProgress are shown", #shown == 4 and more == 0, table.concat(uids, ","))
	check("rarest first: Legendary, Rare, then Commons", shown[1].uid == "c" and shown[2].uid == "b", table.concat(uids, ","))
	check("golden before plain at the same rarity", shown[3].uid == "g" and shown[4].uid == "a", table.concat(uids, ","))
	check("golden flag is passed on", shown[3].golden == true and shown[4].golden == false)
	check("Restored / Displayed / Unopened never shown", not table.find(uids, "d") and not table.find(uids, "e") and not table.find(uids, "f"))

	local skipped = Pick(inv, "c", 16)
	check("the item on the bench is not shown twice", skipped[1].uid == "b" and #skipped == 3)

	local big = {}
	for i = 1, 20 do
		big[string.format("u%02d", i)] = { itemId = common, state = "Dirty" }
	end
	local fit, extra = Pick(big, nil, 16)
	check("20 dirty items: 16 shown, +4 more", #fit == 16 and extra == 4, `{#fit} +{extra}`)
	check("same rarity: stable order by item then uid", fit[1].uid == "u01" and fit[16].uid == "u16")
	local again = Pick(big, nil, 16)
	local same = true
	for i = 1, 16 do
		if again[i].uid ~= fit[i].uid then
			same = false
		end
	end
	check("calling again gives the same order (items don't jump around)", same)

	-- the "Ready to sell" half (2026-12-12)
	local ready = Pick(inv, nil, 8, { Restored = true })
	check("Ready half: only Restored items that are not on display", #ready == 1 and ready[1].uid == "d")
	local held = Pick(inv, function(uid)
		return uid == "c"
	end, 16)
	check("an item a staff NPC carries is left off", #held == 3 and held[1].uid == "b")
	local IsReadySlot = require(script.Parent.Parent.Services.StorageShelfService).IsReadySlot
	local readyRoom, readyAll = 0, 0
	for i = 1, 32 do
		if IsReadySlot(i) then
			readyAll += 1
			readyRoom += if i <= 16 then 1 else 0
		end
	end
	check("half of the slots are Ready slots (8 of 16, 16 of 32)", readyRoom == 8 and readyAll == 16, `{readyRoom}, {readyAll}`)

	check("empty inventory: nothing, 0 more", #(Pick({}, nil, 16)) == 0 and select(2, Pick({}, nil, 16)) == 0)
	check("nil inventory (data not loaded): nothing", #(Pick(nil, nil, 16)) == 0)
	check("unknown item id is ignored", #(Pick({ x = { itemId = "NotAnItem", state = "Dirty" } }, nil, 16)) == 0)
	check("rarity index exists for every rarity used", Rarities.Common.index < Rarities.Rare.index and Rarities.Rare.index < Rarities.Legendary.index)

	-- Storage Racks props in the room (StorageShelfService.RackModels)
	local RackModels = require(script.Parent.Parent.Services.StorageShelfService).RackModels
	local function same(list: { string }, want: string): boolean
		return table.concat(list, ",") == want
	end
	check("racks level 0: only the messy boxes", same(RackModels(0, false), "Level0"), table.concat(RackModels(0, false), ","))
	check("racks level 1: tidy bins, no mess", same(RackModels(1, false), "Level1"))
	check("racks level 3: levels 1-3 stack up", same(RackModels(3, false), "Level1,Level2,Level3"))
	check("racks level 5: all five", same(RackModels(5, false), "Level1,Level2,Level3,Level4,Level5"))
	check("racks: nil / bad level counts as 0", same(RackModels(nil, nil), "Level0") and same(RackModels("x" :: any, nil), "Level0"))
	check("racks: level above 5 is capped", same(RackModels(9, false), "Level1,Level2,Level3,Level4,Level5"))
	check("with the annex, the level 4 pallet moves into it", same(RackModels(5, false, true), "Level1,Level2,Level3,Level4Annex,Level5"))
	check("without the annex, the pallet stays in the room", same(RackModels(4, false, false), "Level1,Level2,Level3,Level4"))
	check("Big Storage pass adds the cabinet", same(RackModels(2, true), "Level1,Level2,BigStorage") and same(RackModels(0, true), "Level0,BigStorage"))
	local templates = game:GetService("ServerStorage"):FindFirstChild("StorageRackLevels")
	local missing = {}
	for _, name in RackModels(5, true) do
		if not (templates and templates:FindFirstChild(name)) then
			table.insert(missing, name)
		end
	end
	for _, extra in { "Level0", "Level4Annex" } do
		if not (templates and templates:FindFirstChild(extra)) then
			table.insert(missing, extra)
		end
	end
	check("ServerStorage.StorageRackLevels has every model", #missing == 0, table.concat(missing, ","))
	-- Stockroom Annex: opens with the Back Room; every shop has the hidden annex, the archway plug and slots 17..32
	local AnnexOpen = require(script.Parent.Parent.Services.StorageShelfService).AnnexOpen
	check("annex opens with the Back Room", AnnexOpen({ BackRoom = 1 }) == true)
	check("annex closed without the Back Room", AnnexOpen({}) == false and AnnexOpen({ BackRoom = 0 }) == false and AnnexOpen(nil) == false)
	check("annex ignores a bad value", AnnexOpen({ BackRoom = "1" }) == false)
	local plotProblems = {}
	for _, plot in (workspace:FindFirstChild("Plots") and workspace.Plots:GetChildren() or {}) do
		local room = plot:FindFirstChild("StorageRoom")
		local shelvesFolder = plot:FindFirstChild("StorageShelves")
		if room and shelvesFolder then
			if not (room:FindFirstChild("Annex") and room:FindFirstChild("WallBackGate") and room:FindFirstChild("WallBackTop")) then
				table.insert(plotProblems, plot.Name .. " annex/arch parts")
			end
			local own, annexSlots = 0, 0
			for _, s in shelvesFolder:GetChildren() do
				local i = s:GetAttribute("SlotIndex")
				if type(i) == "number" then
					if s:GetAttribute("Annex") == true then
						annexSlots += 1
						if i < 17 or i > 32 then table.insert(plotProblems, `{plot.Name} annex slot index {i}`) end
					else
						own += 1
						if i > 16 then table.insert(plotProblems, `{plot.Name} room slot index {i}`) end
					end
				end
			end
			if own ~= 16 or annexSlots ~= 16 then
				table.insert(plotProblems, `{plot.Name} has {own} room + {annexSlots} annex slots`)
			end
		end
	end
	check("every shop: arch parts + 16 room slots + 16 annex slots (17..32)", #plotProblems == 0, table.concat(plotProblems, "; "))
	-- the Upgrades config and the props must agree on the top level
	local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
	check("Storage Racks max level matches the props (5)", Upgrades.StorageRacks.maxLevel == 5, Upgrades.StorageRacks.maxLevel)
	check("the Back Room upgrade still exists (it opens the annex)", Upgrades.BackRoom ~= nil)

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[StorageShelfCheck]", line)
		end
	end
	print(`[StorageShelfCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return StorageShelfCheck
