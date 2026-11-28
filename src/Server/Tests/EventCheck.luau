-- EventCheck.luau (ServerScriptService.Server.Tests.EventCheck)
-- Purpose: tests the mini events (docs/11_Mini_Events_Plan.md) without waiting for the game clock: the once-a-day schedule
-- (never past closing, every event picked, never twice in a row), Rush Hour (who gets the rush, hot-category bonus, last orders),
-- the Restoration Contest (points per step), Lost Boxes (one box per crate, first come first served, crate level, full delivery
-- spot) and the Top 3 order. Works on a CLONE of EventService in quiet mode with fake players and fake DataService /
-- EconomyService / ShipmentService, so the live event, your profile and other players are never touched.
-- Owner: Dev 3 (Sean). Depends on: EventService, CustomerService (PickWish only), Shared.Config (Events, Crates), Shared.Hours.
-- Run: require(game.ServerScriptService.Server.Tests.EventCheck).run()  (or DevTools testAll)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local EventCheck = {}

function EventCheck.run()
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

	local Events = require(ReplicatedStorage.Shared.Config.Events)
	local Crates = require(ReplicatedStorage.Shared.Config.Crates)
	local Hours = require(ReplicatedStorage.Shared.Hours)
	local Economy = require(ReplicatedStorage.Shared.Config.Economy)
	local root = ServerScriptService.Server
	local kit = Instance.new("Folder")
	kit.Name = "EventCheckKit"
	kit.Parent = ServerScriptService
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	root.Lib:Clone().Parent = kit
	root.Events:Clone().Parent = kit -- EventService requires Events.LostBoxes (quiet mode never calls it)
	local clone = root.Services.EventService:Clone()
	clone.Parent = services

	local ok, err = pcall(function()
		local Service = require(clone)
		local cash = {}
		local granted = {} -- [player] = { crateId, ... }
		local fullSpot = {} -- [player] = true: ShipmentService refuses (delivery spot full)
		local capsules = {} -- MaybeAddTimeCapsule calls (Golden Box)
		Service.Init({
			DataService = {
				GetValue = function(p, path)
					return if path == "level" then p.level else nil
				end,
				IsLoaded = function()
					return true
				end,
			},
			EconomyService = {
				AddCash = function(p, amount)
					cash[p] = (cash[p] or 0) + amount
					return true
				end,
			},
			ShipmentService = {
				GrantCrate = function(p, crateId)
					if fullSpot[p] then
						return false, "tooManyBoxes"
					end
					granted[p] = granted[p] or {}
					table.insert(granted[p], crateId)
					return true, nil, { "uid-" .. crateId }
				end,
				MaybeAddTimeCapsule = function(p, crateId, uids, random)
					-- like the real one: a capsule only when the first roll is under the crate's chance
					local forced = random:NextNumber() < 0.001
					table.insert(capsules, { player = p, crateId = crateId, uids = uids, forced = forced })
					return if forced then 2 else 0
				end,
			},
		})
		local rush = Events.List.RushHour
		local contest = Events.List.RestorationContest
		local lost = Events.List.LostBoxes
		local C = Hours.CYCLE_SECONDS
		local function newPlayer(id: number, name: string, level: number)
			return { UserId = id, Name = name, DisplayName = name, level = level }
		end

		-- ===== The clock =====
		check("clock: the cycle starts at 5:00", math.abs(Service.OffsetOfHour(5) - 0) < 0.01)
		check("clock: 7:00 (shops open) is 96 s into the day", math.abs(Service.OffsetOfHour(7) - 96) < 0.01, Service.OffsetOfHour(7))
		local closeOffset = Service.OffsetOfHour(19)
		check("clock: 19:00 (closing) is about 1371 s into the day", math.abs(closeOffset - 1371.43) < 0.1, closeOffset)
		check("clock: 3:00 at night is found (night runs past 24)", Service.OffsetOfHour(3) ~= nil)

		-- ===== The daily window =====
		local day = 1000 -- a robber night (1000 is even): only day events
		local quietDay = 1001 -- no robber that night: the contest may run
		check("robber nights: day 1000 has the robber, day 1001 doesn't (same rule as RobberService)",
			Service.IsRobberNight(day) and not Service.IsRobberNight(quietDay))
		local open, close = day * C + 96, day * C + closeOffset
		local morning = (day + 1) * C -- 5:00 the next morning: the next game day starts
		for id, def in Events.List do
			local earliest, latest = Service.DayWindow(day, def)
			if def.when == "night" then
				check(`window ({id}, night): starts after closing, ends before 5:00 the next morning`,
					earliest >= close + Events.Schedule.NightDelaySeconds - 0.01
						and latest + Service.TotalSeconds(def) + Events.Schedule.CloseMarginSeconds <= morning + 0.01)
				check(`window ({id}, night): over 1 real minute of possible start times`, latest - earliest > 60, latest - earliest)
			else
				check(`window ({id}): starts FirstDelaySeconds after opening, ends before closing with the margin`,
					math.abs(earliest - (open + Events.Schedule.FirstDelaySeconds)) < 0.01
						and latest + Service.TotalSeconds(def) + Events.Schedule.CloseMarginSeconds <= close + 0.01)
				check(`window ({id}): over 10 real minutes of possible start times`, latest - earliest > 600, latest - earliest)
			end
		end

		-- ===== Schedule: one event a day, inside its window, every event picked, night events never on robber nights =====
		local allInside, picked, nightOnRobber, contestAtDay = true, {}, false, false
		for seed = 1, 300 do
			local d = if seed % 2 == 0 then day else quietDay
			Service._reset(Random.new(seed), true)
			Service.Tick(d * C + 10) -- dawn: plans the day
			local s = Service._state()
			local def = s.plannedEventId and Events.List[s.plannedEventId]
			local earliest, latest = Service.DayWindow(d, def)
			picked[s.plannedEventId] = true
			if def.when == "night" and Service.IsRobberNight(d) then
				nightOnRobber = true
			end
			if def.when == "night" and Hours.shopOpen(Hours.hourAt(s.plannedAt)) then
				contestAtDay = true
			end
			if s.plannedAt == nil or s.plannedAt < earliest or s.plannedAt > latest then
				allInside = false
				break
			end
		end
		check("schedule: 300 random days all start inside their event's window (day events before closing, night before morning)", allInside)
		local all = true
		for id in Events.List do
			all = all and picked[id] == true
		end
		check("schedule: every event gets picked", all)
		check("schedule: a night event never lands on a robber night", not nightOnRobber)
		check("schedule: the Restoration Contest always starts while the shops are closed", not contestAtDay
			and Events.List.RestorationContest.when == "night")
		local onlyDay = true
		for seed = 1, 200 do
			local id = Service.PickEvent(Random.new(seed), nil, true)
			onlyDay = onlyDay and Events.List[id].when ~= "night"
		end
		check("schedule: on a robber night only day events are picked", onlyDay)
		local repeats = 0
		for seed = 1, 100 do
			local last = Service.PickEvent(Random.new(seed), nil)
			if Service.PickEvent(Random.new(seed + 1000), last) == last then
				repeats += 1
			end
		end
		check("schedule: never the same event two days in a row", repeats == 0, repeats)
		-- the contest's planned start comes on a quiet night: the warning starts then (shops closed), and a day check refuses it
		local contestSeed
		for seed = 1, 500 do
			Service._reset(Random.new(seed), true)
			Service.Tick(quietDay * C + 10)
			if Service._state().plannedEventId == "RestorationContest" then
				contestSeed = seed
				break
			end
		end
		if contestSeed then
			local at = Service._state().plannedAt
			Service.Tick(at)
			check("night: the contest's warning starts at its planned night time", Service._state().phase == "Warning" and Service._state().eventId == "RestorationContest")
		else
			check("night: a seed that plans the contest was found", false)
		end
		Service._reset(Random.new(7), true)
		Service.Tick(close - 100) -- a server that starts near closing
		check("schedule: a server that starts too late plans nothing for today", Service._state().plannedAt == nil)
		Service.Tick(close + 50)
		check("schedule: and nothing starts at night", Service._state().phase == "Idle")
		Service._reset(Random.new(42), true)
		Service.Tick(day * C + 10)
		local startAt = Service._state().plannedAt
		Service.Tick(startAt - 1)
		check("schedule: nothing happens before the planned time", Service._state().phase == "Idle")
		Service.Tick(startAt)
		check("schedule: the warning starts at the planned time", Service._state().phase == "Warning")

		-- ===== Rush Hour =====
		Service._reset(Random.new(42), true)
		Service.StartNow("RushHour", 60)
		local s = Service._state()
		check("rush: a hot category is picked", s.hot ~= nil and table.find(Economy.Categories, s.hot) ~= nil, s.hot)
		local veteran = newPlayer(1, "Vet", 5)
		local newbie = newPlayer(2, "New", rush.minLevel - 1)
		local bee = newPlayer(3, "Bee", 9)
		local ann = newPlayer(4, "Ann", 9)
		check("rush warning: no customer changes yet", Service.CustomerMods(veteran) == nil)
		Service.Tick(s.phaseEndsAt)
		s = Service._state()
		check("rush: after the warning the rush starts", s.phase == "Active")
		local mods = Service.CustomerMods(veteran)
		check("rush: a level 5 shop gets faster arrivals and +2 customers",
			mods ~= nil and mods.spawnMult == rush.spawnMult and mods.extraCustomers == rush.extraCustomers and mods.hotCategory == s.hot)
		check(`rush: a shop below level {rush.minLevel} is not flooded`, Service.CustomerMods(newbie) == nil)
		local hot = s.hot
		local cold = Economy.Categories[1] == hot and Economy.Categories[2] or Economy.Categories[1]
		local bonus = Service.RecordSale(veteran, s.runId, 100, 80, hot)
		check("rush sale: a hot-category item pays +20% of its price ($80 -> +$16)", bonus == 16 and cash[veteran] == 16, bonus)
		check("rush sale: another category pays no bonus", Service.RecordSale(veteran, s.runId, 50, 50, cold) == 0)
		check("rush sale: a customer of an earlier event is not counted", Service.RecordSale(veteran, s.runId - 1, 999, 999, hot) == 0)
		check("rush: no contest points during a rush", Service.RecordRestoreStep(veteran, 90, true) == 0)
		Service.RecordSale(bee, s.runId, 166, 166, cold) -- same money as the veteran (116 + 50), fewer customers
		for _ = 1, 3 do
			Service.RecordSale(ann, s.runId, 40, 40, cold)
		end
		Service.Tick(s.phaseEndsAt)
		check("rush: then last orders", Service._state().phase == "LastOrders")
		check("rush last orders: no more rush customers", Service.CustomerMods(veteran) == nil)
		Service.RecordSale(ann, s.runId, 100, 100, cold) -- a rush customer still paying in last orders counts
		Service.Tick(Service._state().phaseEndsAt)
		check("rush: then the event ends", Service._state().phase == "Idle")
		local top = (Service._lastResults() or {}).top or {}
		check("top 3: three players ranked", #top == 3, #top)
		check("top 3: highest score first (Ann $220 after last orders, 4 served)", top[1] and top[1].name == "Ann" and top[1].score == 220 and top[1].count == 4, top[1] and top[1].score)
		check("top 3: a score tie goes to the higher count (Vet 2 served before Bee 1)", top[2] and top[2].name == "Vet" and top[3] and top[3].name == "Bee", top[2] and top[2].name)
		check("top 3: the rush score includes the hot bonus (Vet $166 = 100 + 50 + 16)", top[2] and top[2].score == 166, top[2] and top[2].score)
		check("rush after: a sale of that rush no longer counts", Service.RecordSale(veteran, s.runId, 100, 100, hot) == 0)

		-- ===== Restoration Contest =====
		Service._reset(Random.new(3), true)
		Service.StartNow("RestorationContest", 60)
		local restorer = newPlayer(10, "Res", 1)
		check("contest warning: steps don't count yet", Service.RecordRestoreStep(restorer, 80, false) == 0)
		Service.Tick(Service._state().phaseEndsAt)
		check("contest: then it starts, and there is no hot category or rush", Service._state().phase == "Active" and Service._state().hot == nil and Service.CustomerMods(restorer) == nil)
		check("contest: a step scores its points", Service.RecordRestoreStep(restorer, 80, false) == 80)
		check("contest: the scores are rounded and kept within 0-100", Service.RecordRestoreStep(restorer, 150.4, false) == 100 and Service.RecordRestoreStep(restorer, -5, false) == 0)
		check("contest: a broken score counts nothing", Service.RecordRestoreStep(restorer, 0 / 0, false) == 0)
		Service.RecordRestoreStep(restorer, 70, true) -- the item's last step: 70 points + 1 item
		local other = newPlayer(11, "Oth", 1)
		Service.RecordRestoreStep(other, 90, true)
		check("contest: a rush sale during the contest counts nothing", Service.RecordSale(restorer, Service._state().runId, 500, 500, nil) == 0)
		Service.Tick(Service._state().phaseEndsAt)
		check("contest: no last orders: it ends straight away", Service._state().phase == "Idle")
		top = (Service._lastResults() or {}).top or {}
		check("contest top 3: Res 250 pts (80 + 100 + 0 + 70), 1 item, first", top[1] and top[1].name == "Res" and top[1].score == 250 and top[1].count == 1, top[1] and top[1].score)
		check("contest top 3: Oth 90 pts second", top[2] and top[2].name == "Oth" and top[2].score == 90)

		-- ===== Lost Boxes =====
		Service._reset(Random.new(9), true)
		Service.StartNow("LostBoxes", 60)
		local finder = newPlayer(20, "Fin", 20)
		local low = newPlayer(21, "Low", 1)
		check("lost warning: nothing to grab yet", select(2, Service.ClaimLostBox(finder, 1)) == "over")
		local t0 = Service._state().phaseEndsAt -- the moment the event starts
		Service.Tick(t0)
		s = Service._state()
		check(`lost: one box per crate ({#lost.crates})`, #s.boxes == #lost.crates)
		local droppedNow, dropTimes = 0, {}
		for _, box in s.boxes do
			if box.dropped then
				droppedNow += 1
			end
			table.insert(dropTimes, box.dropAt - t0)
		end
		table.sort(dropTimes)
		local spaced = true
		for i, at in dropTimes do
			spaced = spaced and math.abs(at - (i - 1) * lost.dropIntervalSeconds) < 0.001
		end
		check("lost: only ONE box falls at the start", droppedNow == 1, droppedNow)
		check(`lost: the boxes fall one by one, {lost.dropIntervalSeconds} s apart`, spaced)
		check("lost: the last box still has time to be found",
			dropTimes[#dropTimes] + lost.fallSeconds < lost.lengthSeconds - 30, dropTimes[#dropTimes])
		local firstIndex
		for _, box in s.boxes do
			if box.dropped then
				firstIndex = box.index
			end
		end
		check("lost: a falling box can't be grabbed yet", select(2, Service.ClaimLostBox(finder, firstIndex, t0 + 0.5)) == "falling")
		local notYet
		for _, box in s.boxes do
			if not box.dropped then
				notYet = box.index
			end
		end
		check("lost: a box that hasn't fallen can't be grabbed", select(2, Service.ClaimLostBox(finder, notYet, t0 + 5)) == "falling")
		Service.Tick(t0 + (#lost.crates - 1) * lost.dropIntervalSeconds) -- every box has fallen now
		local allDown = true
		for _, box in Service._state().boxes do
			allDown = allDown and box.dropped
		end
		check("lost: after the last drop time every box is down", allDown)
		local later = t0 + (#lost.crates - 1) * lost.dropIntervalSeconds + lost.fallSeconds + 1 -- all landed
		local crateSet, spotSet, distinctSpots = {}, {}, true
		for _, box in s.boxes do
			crateSet[box.crateId] = true
			local key = tostring(box.spot)
			if spotSet[key] then
				distinctSpots = false
			end
			spotSet[key] = true
		end
		local everyCrate = true
		for _, id in lost.crates do
			everyCrate = everyCrate and crateSet[id] == true
		end
		check("lost: every crate has its box, each at a different spot", everyCrate and distinctSpots)
		local function indexOf(crateId: string): number
			for _, box in Service._state().boxes do
				if box.crateId == crateId then
					return box.index
				end
			end
			return -1
		end
		local estate = indexOf("EstateSale")
		check(`lost: any level may grab any box (a level 1 player takes the Estate Sale box, normally level {Crates.EstateSale.requiredLevel})`,
			lost.respectCrateLevel == false and Service.ClaimLostBox(low, estate, later) == true and granted[low] and granted[low][1] == "EstateSale")
		check("lost: a taken box is gone for everyone", select(2, Service.ClaimLostBox(finder, estate, later)) == "gone")
		local starter = indexOf("Starter")
		fullSpot[finder] = true
		check("lost: a full delivery spot can't grab, and the box stays", select(2, Service.ClaimLostBox(finder, starter, later)) == "tooManyBoxes"
			and not Service._state().boxes[starter].taken)
		fullSpot[finder] = nil
		check("lost: after clearing the spot it works", Service.ClaimLostBox(finder, starter, later) == true)
		check("lost: no limit per player", Service.ClaimLostBox(finder, indexOf("FleaMarket"), later) == true and #granted[finder] == 2)
		check("lost: a box index that doesn't exist is refused", select(2, Service.ClaimLostBox(finder, 99, later)) == "gone")
		Service.Tick(Service._state().phaseEndsAt)
		check("lost: it ends, and the left boxes are gone", Service._state().phase == "Idle" and #Service._state().boxes == 0)
		top = (Service._lastResults() or {}).top or {}
		check("lost top 3: Fin 2 boxes, then Low 1", top[1] and top[1].name == "Fin" and top[1].score == 2 and top[2] and top[2].name == "Low" and top[2].score == 1)
		check("lost after: grabbing is over", select(2, Service.ClaimLostBox(finder, 1, later)) == "over")

		-- ===== Golden Box (Lost Boxes variant) =====
		Service._reset(Random.new(21), true)
		table.clear(capsules)
		Service.StartNow("LostBoxes", 1)
		local g0 = Service._state().phaseEndsAt
		Service.Tick(g0)
		Service.Tick(g0 + (#lost.crates - 1) * lost.dropIntervalSeconds) -- every box down
		local golds, goldenCrate = 0, nil
		for _, box in Service._state().boxes do
			if box.golden then
				golds += 1
				goldenCrate = box.crateId
			end
		end
		check(`golden: exactly {lost.goldenBoxes} golden box`, golds == lost.goldenBoxes, golds)
		local grabber = newPlayer(30, "Gra", 1)
		for _, box in Service._state().boxes do
			Service.ClaimLostBox(grabber, box.index, g0 + 200 - 100) -- all landed, still Active (ends at g0 + 150)
		end
		local forcedFor, plainForced = nil, false
		for _, c in capsules do
			if c.forced and c.crateId == goldenCrate then
				forcedFor = c.crateId
			elseif c.forced then
				plainForced = true
			end
		end
		check("golden: its crate always gets a Time Capsule", forcedFor ~= nil and #capsules == 1, #capsules)
		check("golden: plain boxes get no capsule", not plainForced)

		-- ===== Cashier Challenge =====
		Service._reset(Random.new(4), true)
		local cashierDef = Events.List.CashierChallenge
		local clerk = newPlayer(40, "Clerk", 1)
		Service.StartNow("CashierChallenge", 5)
		check("cashier warning: till checkouts don't count yet", Service.RecordTill(clerk, "Delighted") == 0)
		Service.Tick(Service._state().phaseEndsAt)
		local cmods = Service.CustomerMods(clerk)
		check("cashier: customers come faster, no extra room, no hot category",
			cmods ~= nil and cmods.spawnMult == cashierDef.spawnMult and cmods.extraCustomers == 0 and cmods.hotCategory == nil)
		check("cashier: super fast right change = 3, first try = 2, after a mistake = 1, angry = 0",
			Service.RecordTill(clerk, "Delighted") == 3 and Service.RecordTill(clerk, "Happy") == 2
				and Service.RecordTill(clerk, "Upset") == 1 and Service.RecordTill(clerk, "Angry") == 0)
		check("cashier: an unknown mood counts nothing", Service.RecordTill(clerk, "Confused") == 0)
		check("cashier: a sale isn't a rush sale (no hot bonus, nothing counted twice)", Service.RecordSale(clerk, Service._state().runId, 100, 100, nil) == 0)
		Service.Tick(Service._state().phaseEndsAt)
		check("cashier: then last orders, and the line still counts", Service._state().phase == "LastOrders" and Service.RecordTill(clerk, "Happy") == 2)
		Service.Tick(Service._state().phaseEndsAt)
		top = (Service._lastResults() or {}).top or {}
		check("cashier top 3: 8 points, 5 served", top[1] and top[1].score == 8 and top[1].count == 5, top[1] and top[1].score)

		-- ===== Lucky Delivery =====
		local luckyDef = Events.List.LuckyDelivery
		local mEarliest, mLatest = Service.DayWindow(day, luckyDef)
		local marketClose = day * C + Service.OffsetOfHour(Hours.MARKET_CLOSE)
		check("lucky: it always ends before the Warehouse Market closes",
			mLatest + Service.TotalSeconds(luckyDef) + Events.Schedule.CloseMarginSeconds <= marketClose + 0.01 and mLatest > mEarliest)
		Service._reset(Random.new(6), true)
		local buyer = newPlayer(50, "Buy", 1)
		check("lucky: no luck outside the event", Service.CrateLuck(buyer) == 1)
		Service.StartNow("LuckyDelivery", 5)
		check("lucky warning: no luck yet", Service.CrateLuck(buyer) == 1)
		Service.Tick(Service._state().phaseEndsAt)
		check(`lucky: during the event crates get Rare+ x{luckyDef.rareMult}`, Service.CrateLuck(buyer) == luckyDef.rareMult)
		Service.RecordCrate(buyer, 2)
		Service.RecordCrate(buyer, 0)
		Service.Tick(Service._state().phaseEndsAt)
		check("lucky: luck ends with the event", Service.CrateLuck(buyer) == 1)
		top = (Service._lastResults() or {}).top or {}
		check("lucky top 3: 2 Rare+ finds, 2 crates", top[1] and top[1].score == 2 and top[1].count == 2)
		local Shipment = require(root.Services.ShipmentService) -- LuckyOdds / RollItem are pure
		local starterOdds = Crates.Starter.odds
		local lucky = Shipment.LuckyOdds(starterOdds, 2)
		local sum, rareBefore, rareAfter = 0, 0, 0
		local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
		for rarity, chance in lucky do
			sum += chance
			if Rarities[rarity].index >= Rarities.Rare.index then
				rareAfter += chance
				rareBefore += starterOdds[rarity]
			end
		end
		check("lucky odds: still add up to 100", math.abs(sum - 100) < 0.001, sum)
		check("lucky odds: Rare and up are doubled", math.abs(rareAfter - rareBefore * 2) < 0.001, rareAfter)
		local rolls, rareHits = 4000, 0
		local rr = Random.new(77)
		for _ = 1, rolls do
			local itemId = Shipment.RollItem("Starter", rr, 2)
			local rarity = itemId and require(ReplicatedStorage.Shared.Config.Items)[itemId].rarity
			if rarity and Rarities[rarity].index >= Rarities.Rare.index then
				rareHits += 1
			end
		end
		check(`lucky rolls: about {rareAfter}% Rare+ from a lucky Starter crate`, math.abs(rareHits / rolls * 100 - rareAfter) < 3, rareHits / rolls * 100)

		-- ===== Robber night heads-up =====
		Service._reset(Random.new(8), true)
		local closeAt = day * C + closeOffset -- day 1000 is a robber night
		check("robber heads-up: not in the daytime", Service.RobberHeadsUp(closeAt - 60) == false)
		check("robber heads-up: sent as the shops close on a robber night", Service.RobberHeadsUp(closeAt + 1) == true)
		check("robber heads-up: only once that night", Service.RobberHeadsUp(closeAt + 5) == false)
		local quietClose = quietDay * C + closeOffset
		check("robber heads-up: never on a night without the robber", Service.RobberHeadsUp(quietClose + 1) == false)
		Service._reset(Random.new(8), true)
		check("robber heads-up: not after its time is up", Service.RobberHeadsUp(closeAt + Events.RobberHeadsUp.showSeconds + 1) == false)

		-- ===== Rank on its own =====
		local ranked = Service.Rank({
			a = { userId = 1, name = "Zed", score = 10, count = 1 },
			b = { userId = 2, name = "Amy", score = 10, count = 1 },
			c = { userId = 3, name = "Nobody", score = 0, count = 0 },
		})
		check("rank: a full tie is sorted by name; players who did nothing are left out", #ranked == 2 and ranked[1].name == "Amy")

		-- ===== StartNow (DevTools) =====
		Service._reset(Random.new(1), true)
		check("StartNow: an unknown event is refused", select(2, Service.StartNow("Nope")) == "unknown event")
		check("StartNow: starts the warning", Service.StartNow("RushHour", 5) == true and Service._state().phase == "Warning")
		check("StartNow: refused while an event runs", select(2, Service.StartNow("LostBoxes")) == "an event is already running")
		Service._reset(Random.new(1), true)

		-- ===== CustomerService.PickWish with a hot category =====
		local CustomerService = require(root.Services.CustomerService) -- PickWish is a pure function
		local hits, total = 0, 2000
		local r = Random.new(99)
		for _ = 1, total do
			if CustomerService.PickWish({}, r, { category = "Toys", chance = 0.6 }) == "Toys" then
				hits += 1
			end
		end
		-- 60% hot + 1/5 of the other 40% = 68%
		check("wish: about 68% of rush customers wish for the hot category", math.abs(hits / total - 0.68) < 0.04, hits / total)
		local noHot = 0
		r = Random.new(99)
		for _ = 1, total do
			if CustomerService.PickWish({}, r, nil) == "Toys" then
				noHot += 1
			end
		end
		check("wish: without an event it stays about 20% (1 of 5 categories)", math.abs(noHot / total - 0.2) < 0.04, noHot / total)
		check("wish: an unknown hot category is ignored", CustomerService.PickWish({}, Random.new(1), { category = "Spaceships", chance = 1 }) ~= "Spaceships")
	end)
	kit:Destroy()
	if not ok then
		check("EventCheck completed", false, err)
	end
	for _, line in lines do
		print("[EventCheck] " .. line)
	end
	print("[EventCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return EventCheck
