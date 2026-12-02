-- CriticCheck.luau (ServerScriptService.Server.Tests.CriticCheck)
-- Purpose: Don Kritiko's rules without waiting for a Critic Day (Sean, 2026-11-29): the score and its parts, stars, mutation
-- rolls (only upgrades, never more items than allowed, Masterpiece only at 5 stars), the config adding up, Critic Day planning.
-- Owner: Dev 3 (Sean). Depends on: Services.CriticService (pure functions), Services.EventService (IsCriticDay), Config (Critic,
-- Mutations, Events, Robber). Run (Play, server): require(game.ServerScriptService.Server.Tests.CriticCheck).run()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CriticCheck = {}

function CriticCheck.run()
	local lines, passed, failed = {}, 0, 0
	local function check(label: string, ok: boolean, detail: any?)
		if ok then
			passed += 1
			table.insert(lines, "PASS " .. label)
		else
			failed += 1
			table.insert(lines, "FAIL " .. label .. (if detail ~= nil then ": " .. tostring(detail) else ""))
		end
	end

	local Critic = require(ReplicatedStorage.Shared.Config.Critic)
	local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
	local Events = require(ReplicatedStorage.Shared.Config.Events)
	local Robber = require(ReplicatedStorage.Shared.Config.Robber)
	local Service = require(ServerScriptService.Server.Services.CriticService)
	local EventService = require(ServerScriptService.Server.Services.EventService)

	-- config
	local total = 0
	for _, w in Critic.Weights do
		total += w
	end
	check("weights add up to 100", total == 100, total)
	check("the event exists, is a Critic event, never picked at random", Events.List.CriticVisit ~= nil and Events.List.CriticVisit.kind == "Critic" and Events.List.CriticVisit.weight == 0)
	check("a long warning to prepare (5 min)", Events.List.CriticVisit.warningSeconds >= 240)
	check("the critic mood has a colour", Events.Moods.critic ~= nil)
	local tiersUp, multsUp = true, true
	for i = 2, #Mutations.LIST do
		tiersUp = tiersUp and Mutations.LIST[i].tier > Mutations.LIST[i - 1].tier
		multsUp = multsUp and Mutations.LIST[i].mult > Mutations.LIST[i - 1].mult
	end
	check("mutations: better tiers sell for more", tiersUp and multsUp)
	check("mutations: every one is good (mult > 1)", (function()
		for _, def in Mutations.LIST do
			if def.mult <= 1 then
				return false
			end
		end
		return true
	end)())
	check("mutations: rolls for all 5 star counts, only known kinds", (function()
		for stars = 1, 5 do
			local roll = Mutations.ROLLS[stars]
			if roll == nil then
				return false
			end
			for id in roll.weights do
				if Mutations.BY_ID[id] == nil then
					return false
				end
			end
		end
		return true
	end)())
	check("mutations: Masterpiece only at 5 stars", (function()
		for stars = 1, 4 do
			if (Mutations.ROLLS[stars].weights.Masterpiece or 0) > 0 then
				return false
			end
		end
		return (Mutations.ROLLS[5].weights.Masterpiece or 0) > 0
	end)())
	check("mutations: Mult / Name helpers", Mutations.Mult("Starlit") == 2 and Mutations.Mult(nil) == 1 and Mutations.Name("Gleam", "Tin Robot") == "Gleaming Tin Robot" and Mutations.Name(nil, "Tin Robot") == "Tin Robot")

	-- score
	local empty = { level = 5, exhibits = {}, exhibitSlots = 4, displaySlots = 6, displayFilled = 0, waitingBoxes = 6 }
	local s0 = Service.Score(empty)
	check("an empty, untidy, unattended shop scores 0", s0 == 0, s0)
	check("... and gets 1 star", Service.StarsFor(s0) == 1)
	local great = {
		level = 5, exhibitSlots = 4, displaySlots = 6, displayFilled = 6, waitingBoxes = 0, painted = true, skinned = true,
		present = true, greeted = true,
		exhibits = { { rarity = 5, stars = 3, golden = true }, { rarity = 5, stars = 3 }, { rarity = 4, stars = 3 }, { rarity = 3, stars = 2 } },
	}
	local s1, parts = Service.Score(great)
	check("a full, tidy, styled shop with great pedestals, owner there and greeting, scores 90+", s1 >= 90, s1)
	check("... 5 stars", Service.StarsFor(s1) == 5)
	check("parts are all 0..1", (function()
		for _, v in parts do
			if v < 0 or v > 1 then
				return false
			end
		end
		return true
	end)())
	local away = table.clone(great)
	away.present, away.greeted = false, false
	check("being away costs exactly present + greet", s1 - Service.Score(away) == Critic.Weights.present + Critic.Weights.greet, s1 - Service.Score(away))
	check("level matters: the same Epic counts for more at level 5 than at level 40",
		Service.ItemPoints(4, 1, false, 5) > Service.ItemPoints(4, 1, false, 40))
	check("item points stay 0..1", Service.ItemPoints(8, 3, true, 1) <= 1 and Service.ItemPoints(1, 1, false, 50) >= 0)
	check("stars thresholds", Service.StarsFor(34) == 1 and Service.StarsFor(35) == 2 and Service.StarsFor(65) == 4 and Service.StarsFor(80) == 5 and Service.StarsFor(100) == 5)

	-- mutation rolls
	local items = {}
	for i = 1, 6 do
		table.insert(items, { uid = "u" .. i })
	end
	local rng = Random.new(42)
	local maxGiven, sawMaster, sawBelow5Master, downgrade = 0, false, false, false
	for _ = 1, 400 do
		for stars = 1, 5 do
			local out = Service.RollMutations(stars, items, rng)
			maxGiven = math.max(maxGiven, #out)
			if #out > Mutations.ROLLS[stars].items then
				maxGiven = 99
			end
			for _, m in out do
				if m.mutation == "Masterpiece" then
					if stars == 5 then
						sawMaster = true
					else
						sawBelow5Master = true
					end
				end
			end
		end
	end
	check("rolls never mutate more items than the table allows", maxGiven <= 3, maxGiven)
	check("Masterpiece can come at 5 stars, never below", sawMaster and not sawBelow5Master)
	local masters = { { uid = "m1", mutation = "Masterpiece" }, { uid = "m2", mutation = "Masterpiece" }, { uid = "m3", mutation = "Masterpiece" } }
	for _ = 1, 200 do
		if #Service.RollMutations(5, masters, rng) > 0 then
			downgrade = true
		end
	end
	check("an item never gets a lower (or equal) mutation than it has", not downgrade)
	check("no pedestal items = nothing to roll", #Service.RollMutations(5, {}, rng) == 0)

	-- Critic Day
	check("Critic Day: every EveryNthDay-th day (3, 6, 9 ... even with a robber that night: he visits by day)", (function()
		for day = 1, 30 do
			if EventService.IsCriticDay(day) ~= (day % Critic.EveryNthDay == 0) then
				return false
			end
		end
		return true
	end)())
	check("a day event: no night window", Events.List.CriticVisit.when ~= "night")
	check("the whole visit (warning + tour) fits inside shop hours", (function()
		local earliest, latest = EventService.DayWindow(Critic.EveryNthDay, Events.List.CriticVisit)
		return latest > earliest
	end)())
	check("not on other days", not EventService.IsCriticDay(Critic.EveryNthDay + 1))

	for _, line in lines do
		print("[CriticCheck] " .. line)
	end
	print("[CriticCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return CriticCheck
