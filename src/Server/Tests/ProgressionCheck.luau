-- ProgressionCheck.luau (ServerScriptService.Server.Tests.ProgressionCheck)
-- Purpose: tests Restorer titles and milestone boxes (Config/Titles, Shared/Titles, ProgressionService) and the new XP road
-- (Formulas.xpToNext from level 15, Formulas.saleXp, tool levels 4-5). Works on a CLONE of ProgressionService with a fake
-- DataService / ShipmentService and fake players, so your profile is never touched.
-- Owner: Dev 3 (Sean). Depends on: ProgressionService, Shared.Titles, Shared.Formulas, Shared.Config (Titles, Upgrades, Economy).
-- Run: require(game.ServerScriptService.Server.Tests.ProgressionCheck).run()  (or DevTools testAll)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProgressionCheck = {}

function ProgressionCheck.run()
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

	local Titles = require(ReplicatedStorage.Shared.Titles)
	local TitleConfig = require(ReplicatedStorage.Shared.Config.Titles)
	local Formulas = require(ReplicatedStorage.Shared.Formulas)
	local Economy = require(ReplicatedStorage.Shared.Config.Economy)
	local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
	local Crates = require(ReplicatedStorage.Shared.Config.Crates)

	local root = ServerScriptService.Server
	local kit = Instance.new("Folder")
	kit.Name = "ProgressionCheckKit"
	kit.Parent = ServerScriptService
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	root.Lib:Clone().Parent = kit
	local clone = root.Services.ProgressionService:Clone()
	clone.Parent = services

	local ok, err = pcall(function()
		-- ===== config =====
		local ids, prevLevel, sane = {}, 0, true
		for _, def in TitleConfig.Level do
			sane = sane and not ids[def.id] and def.level > prevLevel and type(def.text) == "string"
			ids[def.id] = true
			prevLevel = def.level
		end
		check("config: level titles have unique ids, rising levels and text", sane and TitleConfig.Level[1].level == 1)
		check("config: the last level title is at the level cap", TitleConfig.Level[#TitleConfig.Level].level == Economy.MaxLevel)
		local cratesOk = true
		for _, m in TitleConfig.Milestones do
			cratesOk = cratesOk and Crates[m.crate] ~= nil and Crates[m.crate].price > 0
		end
		check("config: every milestone box is a real paid crate", cratesOk)

		-- ===== Shared/Titles =====
		local none, insider = {}, { DF_Insider = true }
		check("titles: level 1 owns only Novice Cleaner", #Titles.Unlocked(1, none) == 1 and Titles.Unlocked(1, none)[1].id == "Novice")
		check("titles: level 22 owns the 5 titles up to Journeyman", #Titles.Unlocked(22, none) == 5)
		check("titles: Auto = the newest level title", Titles.Auto(22, none).id == "Journeyman")
		check("titles: Auto keeps Shop Insider for group members (as before titles)", Titles.Auto(22, insider).id == "Insider")
		check("titles: a picked, owned title is worn", Titles.Resolve("Apprentice", 22, none).id == "Apprentice")
		check("titles: a picked title you don't own falls back to Auto", Titles.Resolve("LivingLegend", 22, none).id == "Journeyman")
		check("titles: an unknown pick falls back to Auto", Titles.Resolve("Hacker", 22, none).id == "Journeyman")
		check("titles: Insider can't be worn without the group", Titles.Resolve("Insider", 22, none).id == "Journeyman")
		check("titles: the display adds the icon", Titles.Display(Titles.Find("Insider")) == "🏛️ Vault Insider" and Titles.Display(Titles.Find("Master")) == "Master Restorer")
		-- one title at a time (2026-11-29): Founder / One of One / VIP are special titles; Auto = the first one owned, in that order
		local founder = { DF_Founder = true, DF_OneOfOne = true, DF_VIP = true, DF_Insider = true }
		check("titles: Auto picks Founder above One of One, VIP and Insider", Titles.Auto(22, founder).id == "Founder")
		check("titles: Auto picks VIP above Insider", Titles.Auto(22, { DF_VIP = true, DF_Insider = true }).id == "VIP")
		check("titles: Founder can't be worn without the role", Titles.Resolve("Founder", 50, insider).id == "Insider")
		check("titles: a founder can still wear a level title", Titles.Resolve("Apprentice", 22, founder).id == "Apprentice")
		check("titles: the Founder shows with a crown, the dev title as THE ARCHITECT",
			Titles.Display(Titles.Find("Founder")) == "👑 Founder" and Titles.Display(Titles.Find("OneOfOne")) == "THE ARCHITECT")
		check("titles: only Ace is The Architect; the other devs show LEAD DEVELOPER", TitleConfig.ArchitectUserId == 2515374038
			and Titles.Display(Titles.Find("Developer")) == "LEAD DEVELOPER" and Titles.Auto(22, { DF_Developer = true }).id == "Developer")
		check("titles: a VIP's own text replaces \"VIP\"", Titles.Display(Titles.Find("VIP"), "Dust Whisperer") == "★ Dust Whisperer"
			and Titles.Display(Titles.Find("VIP"), "") == "★ VIP")
		check("titles: styles by id", Titles.Style("Founder") == "Founder" and Titles.Style("Master") == "Level" and Titles.Style(nil) == "Level")
		-- admin-given titles + Content Creator + the Founder's one account (Sean 2026-12-08)
		local givenCC = { given = { ContentCreator = true } }
		check("given: an admin-given title is owned and can be worn", Titles.Resolve("ContentCreator", 22, givenCC).id == "ContentCreator")
		check("given: Content Creator can't be worn without being given", Titles.Resolve("ContentCreator", 22, none).id == "Journeyman")
		check("OG: admin-giveable, not worn until given, then worn", Titles.Giveable(Titles.Find("OG")) and Titles.Find("OG").attribute == nil
			and Titles.Resolve("OG", 22, none).id == "Journeyman" and Titles.Resolve("OG", 22, { given = { OG = true } }).id == "OG")
		check("given: a given level title is owned below its level", Titles.Owns(Titles.Find("LivingLegend"), 3, { given = { LivingLegend = true } }))
		check("given: Founder, The Architect and Lead Developer can never be given",
			not Titles.Owns(Titles.Find("Founder"), 50, { given = { Founder = true } })
			and not Titles.Owns(Titles.Find("OneOfOne"), 50, { given = { OneOfOne = true } })
			and not Titles.Owns(Titles.Find("Developer"), 50, { given = { Developer = true } }))
		local giveable, hasLocked, hasCC = Titles.GiveableList(), false, false
		for _, def in giveable do
			hasLocked = hasLocked or def.locked == true
			hasCC = hasCC or def.id == "ContentCreator"
		end
		check("given: the admin list has Content Creator and no locked title", hasCC and not hasLocked and #giveable > 10, #giveable)
		check("content creator: shows CONTENT CREATOR in its own style", Titles.Display(Titles.Find("ContentCreator")) == "CONTENT CREATOR"
			and Titles.Style("ContentCreator") == "ContentCreator" and Titles.Find("ContentCreator").attribute == nil)
		local collector = Titles.Find("TopCollector")
		check("leader: a place 1-5 owns the title, nothing / 0 doesn't", Titles.Owns(collector, 1, { DF_TopCollectors = 3 })
			and not Titles.Owns(collector, 1, {}) and not Titles.Owns(collector, 1, { DF_TopCollectors = 0 }))
		check("leader: shows the place", Titles.Display(collector, nil, 1) == "📖 #1 Collector" and Titles.Display(Titles.Find("TopTycoon"), nil, 4) == "💰 #4 Tycoon"
			and Titles.Display(collector) == "📖 Top Collector", Titles.Display(collector, nil, 1))
		check("founder: only Sean's account (852433571)", TitleConfig.FounderUserId == 852433571 and Titles.Find("Founder").locked == true)
		-- the friend boost (2026-11-29): 5% a friend, max 25%
		local FriendBoost = require(game:GetService("ServerScriptService").Server.Services.FriendBoostService)
		check("friend boost: none alone, 5% a friend, 25% max", FriendBoost.FractionFor(0) == 0 and math.abs(FriendBoost.FractionFor(1) - 0.05) < 1e-9
			and math.abs(FriendBoost.FractionFor(3) - 0.15) < 1e-9 and math.abs(FriendBoost.FractionFor(9) - 0.25) < 1e-9)
		local c = Titles.Claimable(37, { ["20"] = true })
		check("milestones: level 37 with 20 taken can claim 25, 30, 35", #c == 3 and c[1] == 25 and c[3] == 35, #c)
		check("milestones: below level 20 nothing", #Titles.Claimable(19, {}) == 0)
		check("titles: a new title only at its own level", Titles.NewAt(20) ~= nil and Titles.NewAt(21) == nil)

		-- ===== ProgressionService (fakes) =====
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
		local granted, full, capsules = {}, {}, {}
		local fakeShip = {
			GrantCrate = function(p, crateId)
				if full[p] then
					return false, "tooManyBoxes"
				end
				table.insert(granted, crateId)
				return true, nil, { "uid" }
			end,
			MaybeAddTimeCapsule = function(p, crateId, uids, random)
				table.insert(capsules, random:NextNumber() < 0.001)
				return 2
			end,
		}
		local Service = require(clone)
		Service.Init({ DataService = fakeDS, ShipmentService = fakeShip })
		local p = { UserId = 1, Name = "P", attrs = {} }
		store[p] = { level = 22, titleChoice = "", milestonesClaimed = {} }
		check("service: Auto wears Journeyman at level 22", Service.CurrentTitle(p).id == "Journeyman")
		check("service: pick an owned title", Service.SetTitle(p, "Apprentice") == true and store[p].titleChoice == "Apprentice"
			and Service.CurrentTitle(p).id == "Apprentice")
		check("service: a locked title is refused and nothing changes", select(2, Service.SetTitle(p, "LivingLegend")) == "locked" and store[p].titleChoice == "Apprentice")
		check("service: unknown / bad ids are refused", select(2, Service.SetTitle(p, "Nope")) == "unknown" and select(2, Service.SetTitle(p, 5)) == "bad"
			and select(2, Service.SetTitle(p, string.rep("x", 50))) == "bad")
		check("service: back to Auto with \"\"", Service.SetTitle(p, "") == true and Service.CurrentTitle(p).id == "Journeyman")
		check("service: Content Creator is refused until it is given", select(2, Service.SetTitle(p, "ContentCreator")) == "locked")
		store[p].titlesGiven = { ContentCreator = true }
		check("service: once given (saved titlesGiven) it can be worn", Service.SetTitle(p, "ContentCreator") == true
			and Service.CurrentTitle(p).id == "ContentCreator")
		store[p].titlesGiven = {}
		check("service: taken back, they fall back to Auto", Service.CurrentTitle(p).id == "Journeyman")
		Service.SetTitle(p, "")
		check("milestone: not reached is refused", select(2, Service.ClaimMilestone(p, 25)) == "notReached")
		check("milestone: not a milestone / bad value is refused", select(2, Service.ClaimMilestone(p, 21)) == "bad" and select(2, Service.ClaimMilestone(p, "20")) == "bad")
		full[p] = true
		check("milestone: a full delivery spot can't claim, and the box keeps waiting",
			select(2, Service.ClaimMilestone(p, 20)) == "tooManyBoxes" and not store[p].milestonesClaimed["20"] and #granted == 0)
		full[p] = nil
		check("milestone: after clearing the spot it is given (Flea Market at 20)", Service.ClaimMilestone(p, 20) == true and granted[1] == "FleaMarket"
			and store[p].milestonesClaimed["20"] == true)
		check("milestone: only once", select(2, Service.ClaimMilestone(p, 20)) == "claimed" and #granted == 1)
		store[p].level = 50
		Service.ClaimMilestone(p, 50)
		check("milestone: the level 50 box holds a Time Capsule", capsules[1] == true)

		-- ===== XP road =====
		local total = 0
		for lv = 1, Economy.MaxLevel - 1 do
			total += Formulas.xpToNext(lv)
		end
		check("xp: levels 1-14 are unchanged (16,078 to reach 15)", (function()
			local s = 0
			for lv = 1, 14 do
				s += Formulas.xpToNext(lv)
			end
			return s == 16078
		end)())
		check("xp: level 50 needs about 250,000 XP in total (was ~392,000)", total > 240000 and total < 260000, total)
		check("xp: every level costs more than the one before", (function()
			for lv = 2, Economy.MaxLevel - 1 do
				if Formulas.xpToNext(lv) <= Formulas.xpToNext(lv - 1) then
					return false
				end
			end
			return true
		end)())
		check("xp: selling gives 20% of the restore XP (Epic tier 1: 80 -> 16)", Formulas.saleXp("TinRobot") == 16, Formulas.saleXp("TinRobot"))

		-- ===== tool levels 4-5 =====
		local toolsOk = true
		for _, id in { "CleaningBrush", "Polisher", "TesterKit" } do
			local up = Upgrades[id]
			toolsOk = toolsOk and up.maxLevel == 5 and #up.costs == 5 and #up.requiredLevel == 5
			for _, values in up.effect do
				toolsOk = toolsOk and #values == 5
			end
			for lv = 2, 5 do
				toolsOk = toolsOk and up.costs[lv] > up.costs[lv - 1] and up.requiredLevel[lv] > up.requiredLevel[lv - 1]
			end
		end
		check("tools: Brush, Polisher and Tester Kit have 5 levels, each dearer and later", toolsOk)
		local b = Upgrades.CleaningBrush.effect.wipeSpeedMult
		check("tools: levels 4-5 are small steps (Brush +0.15, +0.1)", math.abs(b[4] - b[3] - 0.15) < 1e-6 and math.abs(b[5] - b[4] - 0.1) < 1e-6)
		check("tools: the quality bonus still tops out at +10", Upgrades.Polisher.effect.qualityBonus[5] + Upgrades.TesterKit.effect.qualityBonus[5] == 10)
	end)
	kit:Destroy()
	if not ok then
		check("ProgressionCheck completed", false, err)
	end
	for _, line in lines do
		print("[ProgressionCheck] " .. line)
	end
	print("[ProgressionCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return ProgressionCheck
