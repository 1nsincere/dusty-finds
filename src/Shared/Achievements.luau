-- Achievements.luau (ReplicatedStorage.Shared.Achievements)
-- Purpose: pure helpers for achievements (Config/Achievements): progress and what is unlocked, worked out from a player's data
-- ({ stats = {...}, collection = {...} }: the saved table on the server, ClientState's copy on the client). Nothing is saved: every
-- achievement counts a number that never goes down, so "unlocked" is simply "progress >= target". The server (ProgressionService)
-- uses UnlockedSet to check achievement titles; the client (AchievementsController) shows progress. No state, no yielding.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (Achievements, Items).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local List = require(Config:WaitForChild("Achievements"))
local Items = require(Config:WaitForChild("Items"))

local Achievements = {}

local byId: { [string]: any } = {}
for _, def in List.List do
	byId[def.id] = def
end

-- The achievement with this id, or nil.
function Achievements.Find(id: any): { [string]: any }?
	return if type(id) == "string" then byId[id] else nil
end

-- Does item definition `item` count for this "found" achievement (its rarity / category filter)?
local function matches(def: any, item: any): boolean
	-- story items (the intro lantern, docs/24) never count: old players skip the intro and could never finish "every X"
	return item.story ~= true and (def.rarity == nil or item.rarity == def.rarity) and (def.category == nil or item.category == def.category)
end

-- How many items an "every X" achievement needs (target nil = all matching items in Config/Items).
function Achievements.Target(def: any): number
	if def.target then
		return def.target
	end
	local n = 0
	for _, item in Items do
		if type(item) == "table" and item.id and matches(def, item) then
			n += 1
		end
	end
	return n
end

-- current, target for one achievement. `data` = { stats = {...}, collection = {...} } (missing parts count as 0).
function Achievements.Progress(def: any, data: any): (number, number)
	local target = Achievements.Target(def)
	local current = 0
	if type(data) ~= "table" then
		return 0, target
	end
	if def.kind == "stat" then
		local stats = data.stats
		local v = if type(stats) == "table" then stats[def.stat] else nil
		current = if type(v) == "number" then v else 0
	elseif def.kind == "found" or def.kind == "golden" then
		local collection = data.collection
		if type(collection) == "table" then
			for itemId, entry in collection do
				local item = Items[itemId]
				if type(entry) == "table" and entry.found and type(item) == "table" then
					if def.kind == "golden" then
						if entry.golden == true then
							current += 1
						end
					elseif matches(def, item) then
						current += 1
					end
				end
			end
		end
	end
	return math.min(current, target), target
end

function Achievements.IsDone(def: any, data: any): boolean
	local current, target = Achievements.Progress(def, data)
	return target > 0 and current >= target
end

-- { [achievementId] = true } for every unlocked achievement.
function Achievements.UnlockedSet(data: any): { [string]: boolean }
	local set = {}
	for _, def in List.List do
		if Achievements.IsDone(def, data) then
			set[def.id] = true
		end
	end
	return set
end

-- done, total (for "7 / 23" in the window).
function Achievements.Count(data: any): (number, number)
	local done = 0
	for _, def in List.List do
		if Achievements.IsDone(def, data) then
			done += 1
		end
	end
	return done, #List.List
end

return Achievements
