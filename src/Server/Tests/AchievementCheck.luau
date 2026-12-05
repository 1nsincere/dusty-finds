-- AchievementCheck.luau (ServerScriptService.Server.Tests.AchievementCheck)
-- Purpose: tests achievements (Config/Achievements, Shared/Achievements) and their titles (Shared/Titles + ProgressionService.SetTitle):
-- config sanity, progress from stats / collection, hidden ones, the title can only be worn once the SAVED data says it is earned.
-- Works on a CLONE of ProgressionService with a fake DataService and fake players, so your profile is never touched.
-- Owner: Dev 3 (Sean). Depends on: ProgressionService, Shared.Achievements, Shared.Titles, Shared.Config (Achievements, Titles, Items).
-- Run: require(game.ServerScriptService.Server.Tests.AchievementCheck).run()  (or DevTools testAll)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AchievementCheck = {}

function AchievementCheck.run()
	local lines = {}
	local passed, failed = 0, 0
	local function check(label: string, ok: boolean, detail: any?)
		if ok then
			passed += 1
			table.insert(lines, "PASS " .. label)
		else
			failed += 1
			table.insert(lines, "FAIL " .. label .. (if detail ~= nil then ": " .. tostring(detail) else ""))
		end
	end

	local Achievements = require(ReplicatedStorage.Shared.Achievements)
	local Config = require(ReplicatedStorage.Shared.Config.Achievements)
	local Titles = require(ReplicatedStorage.Shared.Titles)
	local TitleConfig = require(ReplicatedStorage.Shared.Config.Titles)
	local Items = require(ReplicatedStorage.Shared.Config.Items)

	local root = ServerScriptService.Server
	local kit = Instance.new("Folder")
	kit.Name = "AchievementCheckKit"
	kit.Parent = ServerScriptService
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	root.Lib:Clone().Parent = kit
	local clone = root.Services.ProgressionService:Clone()
	clone.Parent = services

	local ok, err = pcall(function()
		-- ===== config =====
		local ids, groups, sane = {}, {}, true
		for _, g in Config.Groups do
			groups[g.id] = true
		end
		local titleTexts = {}
		for _, def in TitleConfig.Level do
			titleTexts[def.text] = true
		end
		for _, def in TitleConfig.Special do
			titleTexts[def.text] = true
		end
		local clash = nil
		for _, def in Config.List do
			sane = sane and not ids[def.id] and groups[def.group] == true and type(def.name) == "string" and type(def.desc) == "string"
				and type(def.title) == "string" and (def.kind == "stat" or def.kind == "found" or def.kind == "golden")
			ids[def.id] = true
			if titleTexts[def.title] then
				clash = def.title
			end
			titleTexts[def.title] = true
			if Titles.Find(def.id) ~= nil and Titles.Find(def.id).achievement ~= def.id then
				clash = def.id .. " (id)"
			end
		end
		check("config: unique ids, known groups and kinds, every one has a name, goal and title", sane)
		check("config: no achievement title repeats another title's text or id", clash == nil, clash)
		local targetsOk = true
		for _, def in Config.List do
			targetsOk = targetsOk and Achievements.Target(def) > 0
		end
		check("config: every achievement has a target above 0 (every category / rarity has items)", targetsOk)

		-- ===== progress =====
		local A = Achievements.Find
		check("progress: no data = 0 and not done", Achievements.Progress(A("Restore10"), {}) == 0 and not Achievements.IsDone(A("Restore10"), nil))
		local c, t = Achievements.Progress(A("Restore250"), { stats = { restored = 134 } })
		check("progress: stats count (134 / 250 restored)", c == 134 and t == 250, `{c}/{t}`)
		check("progress: reaching the target = done", Achievements.IsDone(A("Restore10"), { stats = { restored = 10 } })
			and not Achievements.IsDone(A("Restore10"), { stats = { restored = 9 } }))
		c = Achievements.Progress(A("Earn1M"), { stats = { earned = 5000000 } })
		check("progress: capped at the target", c == 1000000, c)
		local nToys, toysCollection, oneLegendary = 0, {}, nil
		for id, item in Items do
			if type(item) == "table" and item.category == "Toys" then
				nToys += 1
				toysCollection[id] = { found = true, bestStars = 0, golden = false }
			end
			if type(item) == "table" and item.rarity == "Legendary" and oneLegendary == nil then
				oneLegendary = id
			end
		end
		check("progress: 'every Toys item' targets all Toys items", Achievements.Target(A("AllToys")) == nToys, nToys)
		check("progress: finding every Toys item completes it", Achievements.IsDone(A("AllToys"), { collection = toysCollection }))
		local partial = table.clone(toysCollection)
		local firstKey = next(partial)
		partial[firstKey] = { found = false }
		check("progress: one Toys item not found = not done", not Achievements.IsDone(A("AllToys"), { collection = partial }))
		check("progress: unknown items in the collection are ignored", Achievements.Progress(A("Find10"), { collection = { Hacked = { found = true } } }) == 0)
		check("progress: golden counts golden finds only", Achievements.Progress(A("FirstGolden"), { collection = toysCollection }) == 0
			and Achievements.IsDone(A("FirstGolden"), { collection = { [firstKey] = { found = true, golden = true } } }))
		check("progress: a rarity filter counts that rarity only",
			Achievements.Progress(A("AllLegendary"), { collection = { [oneLegendary] = { found = true }, [firstKey] = { found = true } } }) == 1)
		local set = Achievements.UnlockedSet({ stats = { restored = 300, earned = 20000 }, collection = toysCollection })
		check("unlocked set: Restore10 + Restore250 + Earn10K + AllToys, not Restore1000 / Earn1M",
			set.Restore10 and set.Restore250 and set.Earn10K and set.AllToys and not set.Restore1000 and not set.Earn1M)
		local done, total = Achievements.Count({ stats = { restored = 10 } })
		check("count: done / total", done == 1 and total == #Config.List, `{done}/{total}`)
		check("hidden: Secret Keeper is hidden", A("AllSecret").hidden == true)

		-- ===== Shared/Titles =====
		local titleDef = Titles.Find("Restore10")
		check("titles: an achievement title is found by its achievement id", titleDef ~= nil and titleDef.text == A("Restore10").title)
		check("titles: owned only when attrs.achievements says so", Titles.Owns(titleDef, 50, { achievements = { Restore10 = true } })
			and not Titles.Owns(titleDef, 50, {}) and not Titles.Owns(titleDef, 50, { achievements = {} }))
		check("titles: Auto never picks an achievement title", Titles.Auto(22, { achievements = { Restore10 = true } }).id == "Journeyman")
		check("titles: an owned achievement title is listed in Unlocked", (function()
			for _, def in Titles.Unlocked(1, { achievements = { Restore10 = true } }) do
				if def.id == "Restore10" then
					return true
				end
			end
			return false
		end)())
		check("titles: the display adds the trophy", Titles.Display(titleDef) == "🏆 " .. A("Restore10").title)

		-- ===== ProgressionService (fakes): the server decides from SAVED data =====
		local store = {}
		local fakeDS = {
			GetValue = function(p, path)
				local node = store[p]
				for _, part in string.split(path, ".") do
					if type(node) ~= "table" then
						return nil
					end
					node = node[part]
				end
				return node
			end,
			Set = function(p, path, value)
				local parts = string.split(path, ".")
				local node = store[p]
				for i = 1, #parts - 1 do
					node = node[parts[i]]
				end
				node[parts[#parts]] = value
				return true
			end,
			OnPlayerLoaded = function() end,
		}
		local Service = require(clone)
		Service.Init({ DataService = fakeDS, ShipmentService = {} })
		local p = { UserId = 1, Name = "P", attrs = {} }
		store[p] = { level = 5, titleChoice = "", milestonesClaimed = {}, stats = { restored = 9 }, collection = {} }
		check("service: an achievement title not earned yet is refused", select(2, Service.SetTitle(p, "Restore10")) == "locked" and store[p].titleChoice == "")
		store[p].stats.restored = 10
		check("service: once the saved stats reach it, the title can be worn", Service.SetTitle(p, "Restore10") == true
			and store[p].titleChoice == "Restore10" and Service.CurrentTitle(p).id == "Restore10")
		check("service: other titles still work (Apprentice at level 5)", Service.SetTitle(p, "Apprentice") == true and Service.CurrentTitle(p).id == "Apprentice")
		local q = { UserId = 2, Name = "Q", attrs = {} }
		store[q] = { level = 5, titleChoice = "", milestonesClaimed = {} } -- an old save without stats / collection
		check("service: a save without stats / collection just owns no achievement titles", select(2, Service.SetTitle(q, "Find10")) == "locked"
			and Service.CurrentTitle(q).id == "Apprentice")
	end)
	kit:Destroy()
	if not ok then
		check("AchievementCheck completed", false, err)
	end
	for _, line in lines do
		print("[AchievementCheck] " .. line)
	end
	print("[AchievementCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return AchievementCheck
