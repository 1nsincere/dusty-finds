-- RideGearCheck.luau (ServerScriptService.Server.Tests.RideGearCheck)
-- Purpose: tests the ride gears (RideGearService): each ride pass makes a Tool with no Handle that can't be dropped, and
-- SyncTools gives exactly the owned rides, removes the others and duplicates, and never touches other tools. Uses loose
-- Folders as a pretend Backpack and character, so no real player is touched.
-- Owner: Dev 3 (Sean) / Dev 1 (Ace). Depends on: Services.RideGearService, Shared.Config.Monetization.
-- Run while Playing (Server): require(game.ServerScriptService.Server.Tests.RideGearCheck).run()   Also part of DevTools testAll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RideGearCheck = {}

function RideGearCheck.run()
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

	local RideGearService = require(ServerScriptService.Server.Services.RideGearService)
	local Config = require(ReplicatedStorage.Shared.Config.Monetization)
	local ATTR = RideGearService.ATTRIBUTE

	local ids = RideGearService.RideIds()
	check("the config has the three ride passes", #ids == 3, #ids)
	for i = 2, #ids do
		check(`hotbar order is slowest first ({ids[i - 1]} before {ids[i]})`,
			Config.BY_PASS[ids[i - 1]].ride.speed <= Config.BY_PASS[ids[i]].ride.speed)
	end

	-- one Tool per ride
	for _, id in ids do
		local tool = RideGearService.MakeTool(id)
		check(`{id}: makes a Tool`, tool ~= nil and tool:IsA("Tool"))
		if tool then
			check(`{id}: no Handle needed (nothing held in the hand)`, tool.RequiresHandle == false and tool:FindFirstChild("Handle") == nil)
			check(`{id}: can't be dropped`, tool.CanBeDropped == false)
			check(`{id}: named after the pass`, tool.Name == Config.BY_PASS[id].name, tool.Name)
			check(`{id}: tagged with its ride`, RideGearService.RideOf(tool) == id)
			tool:Destroy()
		end
	end
	check("a pass that isn't a ride makes no Tool", RideGearService.MakeTool("VIP") == nil)
	check("an unknown id makes no Tool", RideGearService.MakeTool("NoSuchPass") == nil)

	-- SyncTools on a pretend Backpack + character
	local backpack = Instance.new("Folder")
	backpack.Name = "RideGearCheckBackpack"
	local character = Instance.new("Folder")
	character.Name = "RideGearCheckCharacter"
	local broom = Instance.new("Tool")
	broom.Name = "Broom"
	broom.Parent = backpack

	local function count(holder: Instance): (number, { [string]: number })
		local total, by = 0, {}
		for _, child in holder:GetChildren() do
			local id = RideGearService.RideOf(child)
			if id then
				total += 1
				by[id] = (by[id] or 0) + 1
			end
		end
		return total, by
	end

	local added, removed = RideGearService.SyncTools({ backpack, character }, backpack, { ids[1], ids[3] })
	local total, by = count(backpack)
	check("owning 2 rides gives 2 gears", added == 2 and removed == 0 and total == 2, `{added}/{removed}/{total}`)
	check("the right 2 gears", by[ids[1]] == 1 and by[ids[3]] == 1 and by[ids[2]] == nil)

	added, removed = RideGearService.SyncTools({ backpack, character }, backpack, { ids[1], ids[3] })
	check("calling again changes nothing (no duplicates)", added == 0 and removed == 0 and (count(backpack)) == 2)

	-- the player is holding one (equipped = in the character): it is kept there, not given twice
	local held = nil
	for _, child in backpack:GetChildren() do
		if RideGearService.RideOf(child) == ids[3] then
			held = child
		end
	end
	if held then
		held.Parent = character
	end
	added, removed = RideGearService.SyncTools({ backpack, character }, backpack, { ids[1], ids[3] })
	check("an equipped gear is kept and not given again", added == 0 and removed == 0 and held ~= nil and held.Parent == character)

	-- a pass taken back: its gear goes, even from the hand
	added, removed = RideGearService.SyncTools({ backpack, character }, backpack, { ids[1] })
	check("a ride no longer owned loses its gear (even when held)", removed == 1 and (count(character)) == 0 and (count(backpack)) == 1)

	-- a stray duplicate is cleaned up
	local extra = RideGearService.MakeTool(ids[1])
	if extra then
		extra.Parent = character
	end
	added, removed = RideGearService.SyncTools({ backpack, character }, backpack, { ids[1] })
	check("a duplicate gear is removed", removed == 1 and (count(backpack)) + (count(character)) == 1)

	-- a gear tagged with a ride that is no longer in the config is removed
	local stale = Instance.new("Tool")
	stale:SetAttribute(ATTR, "OldRide")
	stale.Parent = backpack
	RideGearService.SyncTools({ backpack, character }, backpack, { ids[1] })
	check("a gear for a ride that no longer exists is removed", stale.Parent == nil)

	RideGearService.SyncTools({ backpack, character }, backpack, {})
	check("owning no ride: no gear left", (count(backpack)) == 0 and (count(character)) == 0)
	check("other tools (the Broom) are never touched", broom.Parent == backpack)

	backpack:Destroy()
	character:Destroy()

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[RideGearCheck]", line)
		end
	end
	print(`[RideGearCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return RideGearCheck
