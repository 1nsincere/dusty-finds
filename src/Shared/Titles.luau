-- Titles.luau (ReplicatedStorage.Shared.Titles)
-- Purpose: pure helpers for Restorer titles and milestone boxes (Config/Titles), shared by the server (ProgressionService
-- decides and checks) and the client (TitlesController only shows). No state, no yielding: tests call them directly.
-- Achievement titles (2026-12-05): every achievement in Config/Achievements unlocks a title (id = the achievement id). They are
-- owned when attrs.achievements[id] is true (the server fills it from Shared/Achievements.UnlockedSet); Auto never picks them.
-- Admin-given titles (2026-12-08): attrs.given = { [titleId] = true } (the saved `titlesGiven`) makes any title owned unless it
-- is `locked` (Founder, The Architect, Lead Developer belong to one account each).
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Titles, Shared.Config.Achievements.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Titles"))
local AchievementConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Achievements"))

local Titles = {}

-- One title per achievement, in Config/Achievements order.
local ACHIEVEMENT_TITLES: { { [string]: any } } = {}
for _, ach in AchievementConfig.List do
	table.insert(ACHIEVEMENT_TITLES, { id = ach.id, text = ach.title, icon = "🏆", achievement = ach.id })
end
Titles.Achievement = ACHIEVEMENT_TITLES

-- The title with this id (level or special), or nil.
function Titles.Find(id: string?): { [string]: any }?
	if type(id) ~= "string" then
		return nil
	end
	for _, def in Config.Level do
		if def.id == id then
			return def
		end
	end
	for _, def in Config.Special do
		if def.id == id then
			return def
		end
	end
	for _, def in ACHIEVEMENT_TITLES do
		if def.id == id then
			return def
		end
	end
	return nil
end

-- Does a player of `level` with these unlock attributes ({ DF_Insider = true, ... }) own title `def`?
-- Achievement titles: attrs.achievements = { [achievementId] = true }.
function Titles.Owns(def, level: number?, attrs: { [string]: any }?): boolean
	if def == nil then
		return false
	end
	if def.locked ~= true and attrs ~= nil and type(attrs.given) == "table" and attrs.given[def.id] == true then
		return true -- given by an admin (saved in titlesGiven)
	end
	if def.level then
		return type(level) == "number" and level >= def.level
	end
	if def.achievement then
		local set = attrs and attrs.achievements
		return type(set) == "table" and set[def.achievement] == true
	end
	if def.attribute == nil or attrs == nil then
		return false
	end
	local value = attrs[def.attribute]
	-- leaderboard titles hold the player's place (1-5) instead of true
	return value == true or (def.board ~= nil and type(value) == "number" and value >= 1)
end

-- Every title this player owns: level titles first (lowest first), then special ones, then achievement titles.
function Titles.Unlocked(level: number?, attrs: { [string]: any }?): { { [string]: any } }
	local list = {}
	for _, def in Config.Level do
		if Titles.Owns(def, level, attrs) then
			table.insert(list, def)
		end
	end
	for _, def in Config.Special do
		if Titles.Owns(def, level, attrs) then
			table.insert(list, def)
		end
	end
	for _, def in ACHIEVEMENT_TITLES do
		if Titles.Owns(def, level, attrs) then
			table.insert(list, def)
		end
	end
	return list
end

-- "Auto": the first special title owned, in Config order (Founder, One of One, VIP, Shop Insider); otherwise the newest level title.
function Titles.Auto(level: number?, attrs: { [string]: any }?): { [string]: any }
	for _, def in Config.Special do
		if Titles.Owns(def, level, attrs) then
			return def
		end
	end
	local best = Config.Level[1]
	for _, def in Config.Level do
		if Titles.Owns(def, level, attrs) then
			best = def
		end
	end
	return best
end

-- Can an admin give this title? Every title except the `locked` ones.
function Titles.Giveable(def): boolean
	return def ~= nil and def.locked ~= true
end

-- Every title an admin can give, in the order the admin panel lists them: special, level, achievement.
function Titles.GiveableList(): { { [string]: any } }
	local list = {}
	for _, group in { Config.Special, Config.Level, ACHIEVEMENT_TITLES } do
		for _, def in group do
			if Titles.Giveable(def) then
				table.insert(list, def)
			end
		end
	end
	return list
end

-- The title to wear: the saved choice if it is still owned, else Auto ("" or anything unknown = Auto).
function Titles.Resolve(choice: string?, level: number?, attrs: { [string]: any }?): { [string]: any }
	local picked = Titles.Find(choice)
	if picked and Titles.Owns(picked, level, attrs) then
		return picked
	end
	return Titles.Auto(level, attrs)
end

-- What shows above the head / in the player list: "🏷️ Shop Insider", "Journeyman".
-- `custom` = a VIP's own title text (replaces "VIP", keeps the star).
-- `rank` = a leaderboard title's place (1-5): "📖 #1 Collector".
function Titles.Display(def, custom: string?, rank: number?): string
	if def.display then
		return def.display
	end
	if def.board and type(rank) == "number" and rank >= 1 then
		return `{def.icon or ""} #{math.floor(rank)} {def.rankText or def.text}`
	end
	local text = if def.id == "VIP" and type(custom) == "string" and custom ~= "" then custom else def.text
	return if def.icon then `{def.icon} {text}` else text
end

-- The look of a worn title, by id: Config `style` for special titles, "Level" for level titles, "Level" for unknown ids.
function Titles.Style(id: string?): string
	local def = Titles.Find(id)
	return if def and def.style then def.style else "Level"
end

-- Milestone levels reached and not claimed yet, lowest first. claimed = { ["20"] = true, ... } (string keys, as saved).
function Titles.Claimable(level: number?, claimed: { [string]: any }?): { number }
	local list = {}
	for milestone in Config.Milestones do
		if type(level) == "number" and level >= milestone and not (claimed and claimed[tostring(milestone)]) then
			table.insert(list, milestone)
		end
	end
	table.sort(list)
	return list
end

-- The level title unlocked exactly at `level` (for the "New title!" toast), or nil.
function Titles.NewAt(level: number): { [string]: any }?
	for _, def in Config.Level do
		if def.level == level then
			return def
		end
	end
	return nil
end

return Titles
