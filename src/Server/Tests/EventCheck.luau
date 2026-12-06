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
				-- Don Kritiko (a 5-min warning + a long tour) needs less slack: over 5 min; the short events over 10
				local need = if def.kind == "Critic" then 300 else 600
				check(`window ({id}): over {need / 60} real minutes of possible start times`, latest - earliest > need, latest - earliest)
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
			all = all and (picked[id] == true or Events.List[id].weight == 0) -- weight 0 = planned, not random (Don Kritiko on Critic Days)
		end
		check("schedule: every random event gets picked", all)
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
		for seed = 42, 200 do -- a normal (not VIP) Rush Hour: VIP is tested below
			Service._reset(Random.new(seed), true)
			Service.StartNow("RushHour", 60)
			if not Service._state().vip then
				break
			end
		end
		local s = Service._state()
		check("rush: a normal Rush Hour has no VIP customer type", not s.vip)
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

		-- ===== VIP Rush =====
		local vips = 0
		for seed = 1, 400 do
			Service._reset(Random.new(seed), true)
			Service.StartNow("RushHour", 5)
			if Service._state().vip then
				vips += 1
			end
		end
		check(`vip: about {rush.vipChance * 100}% of Rush Hours are VIP`, math.abs(vips / 400 - rush.vipChance) < 0.07, vips / 400)
		Service._reset(Random.new(11), true)
		Service.StartNow("RushHour", 5)
		Service._setVip(true)
		Service.Tick(Service._state().phaseEndsAt)
		local vipShop = newPlayer(60, "Vip", 5)
		local vm = Service.CustomerMods(vipShop)
		check("vip: every customer is a Collector, no hot category", vm ~= nil and vm.typeId == rush.vipType and vm.hotCategory == nil)
		local vipBonus = Service.RecordSale(vipShop, Service._state().runId, 200, 200, "Toys")
		check(`vip: every sale pays +{rush.vipBonus * 100}% of its price ($200 -> +$50)`, vipBonus == 50 and cash[vipShop] == 50, vipBonus)
		Service._setVip(false)
		check("vip: a normal rush sets no customer type", Service.CustomerMods(vipShop).typeId == nil)

		-- ===== Guess the Price =====
		local Items = require(ReplicatedStorage.Shared.Config.Items)
		local Formulas = require(ReplicatedStorage.Shared.Formulas)
		local guessDef = Events.List.GuessThePrice
		Service._reset(Random.new(12), true)
		local ana, ben, cy = newPlayer(70, "Ana", 1), newPlayer(71, "Ben", 1), newPlayer(72, "Cy", 1)
		check("guess: no guessing outside the event", select(2, Service.SubmitGuess(ana, 100)) == "over")
		Service.StartNow("GuessThePrice", 5)
		check("guess warning: no guessing yet", select(2, Service.SubmitGuess(ana, 100)) == "over")
		local a0 = Service._state().phaseEndsAt
		Service.Tick(a0)
		local g = Service._state().guess
		check("guess: round 1 shows a real item with 1-3 stars and its real sale price",
			g ~= nil and g.round == 1 and Items[g.itemId] ~= nil and g.stars >= 1 and g.stars <= 3
				and table.find(guessDef.rarities, Items[g.itemId].rarity) ~= nil
				and g.price == math.max(1, Formulas.sellPrice(g.itemId, g.stars, g.golden, false)))
		local price = g.price
		check("guess: bad guesses are refused (negative, fractions, text, too big)",
			select(2, Service.SubmitGuess(ana, -1, a0 + 1)) == "bad" and select(2, Service.SubmitGuess(ana, 1.5, a0 + 1)) == "bad"
				and select(2, Service.SubmitGuess(ana, "100", a0 + 1)) == "bad"
				and select(2, Service.SubmitGuess(ana, guessDef.maxGuess + 1, a0 + 1)) == "bad")
		check("guess: a fair guess is taken", Service.SubmitGuess(ana, price, a0 + 1) == true)
		check("guess: one guess per round", select(2, Service.SubmitGuess(ana, price + 1, a0 + 2)) == "already")
		Service.SubmitGuess(ben, price * 2, a0 + 2) -- 100% off
		check("guess: closed once the round's time is up", select(2, Service.SubmitGuess(cy, 5, a0 + guessDef.roundSeconds)) == "closed")
		Service.Tick(a0 + guessDef.roundSeconds) -- the reveal
		local _, guessStats = Service._state()
		check("guess: exact = 100 pts and wins the round; 100% off = 0 pts",
			guessStats[70] and guessStats[70].score == 100 and guessStats[70].count == 1 and guessStats[71] and guessStats[71].score == 0
				and guessStats[71].count == 0)
		check("guess: the answer shows during the reveal", Service._state().guess.stage == "reveal")
		check("guess: no guessing during the reveal", select(2, Service.SubmitGuess(cy, 5, a0 + guessDef.roundSeconds + 1)) == "closed")
		Service.Tick(a0 + guessDef.roundSeconds + guessDef.revealSeconds)
		check("guess: then round 2 starts, open for guesses", Service._state().guess.round == 2 and Service._state().guess.stage == "guess"
			and Service.SubmitGuess(cy, 5, a0 + guessDef.roundSeconds + guessDef.revealSeconds + 1) == true)
		Service.Tick(Service._state().phaseEndsAt)
		top = (Service._lastResults() or {}).top or {}
		check("guess: after the last round the card shows (Ana first)", Service._state().phase == "Idle" and top[1] and top[1].name == "Ana")
		check(`guess: {guessDef.rounds} rounds fit the event length`, guessDef.lengthSeconds == guessDef.rounds * (guessDef.roundSeconds + guessDef.revealSeconds))

		-- ===== Shooting Stars + golden charms =====
		local starDef = Events.List.ShootingStars
		Service._reset(Random.new(13), true)
		local sky = newPlayer(80, "Sky", 1)
		Service.StartNow("ShootingStars", 5)
		local s0 = Service._state().phaseEndsAt
		Service.Tick(s0)
		for t = 1, 5 do
			Service.Tick(s0 + t * starDef.starEverySeconds)
		end
		local ids = {}
		for id in Service._state().stars do
			table.insert(ids, id)
		end
		table.sort(ids)
		check(`stars: one star falls every {starDef.starEverySeconds} s`, #ids == 6, #ids)
		local lastSpawn = s0 + 5 * starDef.starEverySeconds
		check("stars: a falling star can't be caught yet", select(2, Service.CatchStar(sky, ids[#ids], lastSpawn + 0.1)) == "falling")
		local caught = 0
		for _, id in ids do
			if Service.CatchStar(sky, id, lastSpawn + starDef.fallSeconds + 0.1) then
				caught += 1
			end
		end
		check("stars: landed stars can be caught", caught == 6)
		check("stars: a caught star is gone", select(2, Service.CatchStar(sky, ids[1], lastSpawn + 5)) == "gone")
		check(`stars: every star is a golden charm, up to {starDef.maxCharms}`, Service.Charms(sky) == starDef.maxCharms)
		check(`stars: a charm makes one crate's Golden chance x{starDef.goldenMult} and is used up`,
			Service.UseCharm(sky) == starDef.goldenMult and Service.Charms(sky) == starDef.maxCharms - 1)
		check("stars: no charm = normal Golden chance", Service.UseCharm(newPlayer(81, "Nil", 1)) == 1)
		Service.Tick(lastSpawn + 20) -- a new star falls...
		local newest
		for id in Service._state().stars do
			newest = id
		end
		Service.Tick(lastSpawn + 20 + starDef.fallSeconds + starDef.starLifeSeconds + 1) -- ...and fades uncaught
		check("stars: an uncaught star fades", newest ~= nil and Service._state().stars[newest] == nil)
		Service.Tick(Service._state().phaseEndsAt)
		top = (Service._lastResults() or {}).top or {}
		check("stars: the card ranks stars caught (Sky 6)", top[1] and top[1].name == "Sky" and top[1].score == 6)
		check("stars: charms are kept after the event", Service.Charms(sky) == starDef.maxCharms - 1)
		local Shipment2 = require(root.Services.ShipmentService)
		local goldens, n = 0, 6000
		local gr = Random.new(5)
		for _ = 1, n do
			local _, golden = Shipment2.RollItem("Starter", gr, 1, starDef.goldenMult)
			if golden then
				goldens += 1
			end
		end
		check(`charm rolls: Golden about {Economy.GoldenChance * starDef.goldenMult * 100}% with a charm`,
			math.abs(goldens / n - Economy.GoldenChance * starDef.goldenMult) < 0.012, goldens / n)

		-- ===== Early alerts (3 minutes ahead for day events, "Tonight" at closing for night events) =====
		local function planWith(whenWanted: string): boolean
			for seed = 1, 300 do
				Service._reset(Random.new(seed), true)
				Service.Tick(quietDay * C + 10)
				local planned = Service._state().plannedEventId
				if planned and (Events.List[planned].when or "day") == whenWanted then
					return true
				end
			end
			return false
		end
		if planWith("day") then
			local at = Service._state().plannedAt
			check("alert: nothing long before a day event", Service.EventHeadsUp(at - 400) == nil)
			local msg = Service.EventHeadsUp(at - 170)
			check("alert: a day event is announced about 3 minutes ahead", msg ~= nil and string.find(msg, "about 3 minutes", 1, true) ~= nil, msg)
			check("alert: only once", Service.EventHeadsUp(at - 100) == nil)
		else
			check("alert: a seed that plans a day event was found", false)
		end
		if planWith("night") then
			local quietClose = quietDay * C + closeOffset
			check("alert: a night event isn't announced before closing", Service.EventHeadsUp(quietClose - 5) == nil)
			local msg = Service.EventHeadsUp(quietClose + 1)
			check("alert: a night event: \"Tonight: ...\" as the shops close", msg ~= nil and string.find(msg, "Tonight", 1, true) ~= nil, msg)
			check("alert: tonight's alert only once", Service.EventHeadsUp(quietClose + 5) == nil)
		else
			check("alert: a seed that plans a night event was found", false)
		end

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

	-- Event info cards (2026-12-06): every event (and the VIP Rush and the robber night) has its card texts, short enough for a phone
	local MAX_LINE = 48
	local aboutProblems = {}
	local keys = { "RushHourVip", "RobberNight" }
	for id in Events.List do
		table.insert(keys, id)
	end
	for _, key in keys do
		local about = Events.About and Events.About[key]
		if type(about) ~= "table" then
			table.insert(aboutProblems, `{key}: no About`)
		else
			if type(about.tagline) ~= "string" or about.tagline == "" then
				table.insert(aboutProblems, `{key}: no tagline`)
			end
			for _, field in { "prepare", "todo" } do
				local list = about[field]
				if type(list) ~= "table" or #list == 0 then
					table.insert(aboutProblems, `{key}: no {field}`)
				else
					for _, line in list do
						if utf8.len(line) == nil or utf8.len(line) > MAX_LINE then
							table.insert(aboutProblems, `{key}.{field} too long: {line}`)
						end
					end
				end
			end
		end
	end
	check("info cards: every event + VIP Rush + Robber Night has tagline / prepare / todo", #aboutProblems == 0, table.concat(aboutProblems, "; "))
	check("info cards: the XP line has the Top 3 prizes", type(Economy.EventXp) == "table" and #Economy.EventXp == 3)
	check("info cards: close time is set", type(Events.InfoCardSeconds) == "number" and Events.InfoCardSeconds >= 8)
	for _, line in lines do
		print("[EventCheck] " .. line)
	end
	print("[EventCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return EventCheck
