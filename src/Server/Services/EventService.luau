-- EventService.luau (ServerScriptService.Server.Services.EventService)
-- Purpose: the mini events (docs/11_Mini_Events_Plan.md). ONE event per in-game day, picked at random (Config/Events), at a random
-- time while the shops are open (day events, finished before closing) or after closing (the Restoration Contest, finished
-- before the morning, never on a robber night): Warning (chip countdown) -> Active -> LastOrders (Rush Hour
-- only) -> the Top 3 card (EventEnded). Each event scores players its own way (Rush Hour: cash from rush customers; Restoration
-- Contest: points per restoration step; Lost Boxes: boxes found). Everything lives in server memory: nothing is saved.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (Events, DayNight, Crates, Economy), Shared.Hours, DataService, EconomyService,
-- CustomerService (Rush + Cashier: reads CustomerMods; Rush: calls RecordSale; HurryArrivals), RestorationService (Contest:
-- calls RecordRestoreStep), CashierService (Cashier Challenge: calls RecordTill), ShipmentService (Lucky Delivery: reads
-- CrateLuck, calls RecordCrate; Lost Boxes: GrantCrate + MaybeAddTimeCapsule for the Golden Box), Server/Events/LostBoxes (the
-- boxes in the world), Remotes (EventEnded, Notify, Announcement). Also sends the robber-night heads-up (RobberHeadsUp).
-- Clients read the Workspace attributes EventId, EventPhase ("Warning" | "Active" | "LastOrders", nil = no event),
-- EventPhaseEndsAt (server time), EventHotCategory (Rush) and EventBoxesLeft (Lost Boxes), and the Player attribute EventScore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local LostBoxes = require(script.Parent.Parent.Events.LostBoxes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Hours = require(ReplicatedStorage.Shared.Hours)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local DayNight = require(ReplicatedStorage.Shared.Config.DayNight)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)
local Robber = require(ReplicatedStorage.Shared.Config.Robber) -- EveryNthNight: night events never share a night with the robber
local Critic = require(ReplicatedStorage.Shared.Config.Critic) -- EveryNthDay: Don Kritiko's visit (Critic Day)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local ShootingStars = require(script.Parent.Parent.Events.ShootingStars)
local DiscoFever = require(script.Parent.Parent.Events.DiscoFever) -- admin event (docs/39), started through StartAdmin
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)

-- 1240 -> "$1,240" (toasts and the Guess the Price winner line)
local function UiCash(amount: number): string
	local text = tostring(math.floor(amount))
	repeat
		local count
		text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return "$" .. text
end

local EventService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("EventService", DEBUG)

local DataService, EconomyService, CustomerService, ShipmentService = nil, nil, nil, nil
local InventoryService, DisplayService, AdminEventService = nil, nil, nil -- admin events only
local CriticService = nil -- Don Kritiko's tour (optional: tests run without it)
local rng = Random.new()

type Row = { userId: number, name: string, score: number, count: number }
-- dropAt: server time it starts falling; dropped: it is in the world; landAt: it can be grabbed from then on
type Box = { index: number, crateId: string, spot: Vector3, spotName: string, taken: boolean, dropAt: number, dropped: boolean, landAt: number, golden: boolean? }

local state = {
	phase = "Idle", -- "Idle" | "Warning" | "Active" | "LastOrders"
	eventId = nil :: string?,
	runId = 0, -- goes up by one for every event that starts; rush customers carry it (CustomerService eventRun)
	phaseEndsAt = 0, -- server time the current phase ends
	hot = nil :: string?, -- Rush Hour's hot category
	vip = false, -- this Rush Hour is a VIP Rush (Collectors only, +vipBonus per sale)
	boxes = {} :: { Box }, -- Lost Boxes: the boxes out in town this event
	activeAt = 0, -- server time the Active phase began (Guess the Price rounds count from it)
	guess = nil :: any, -- Guess the Price: { round, stage ("guess" | "reveal"), itemId, stars, golden, price, guesses = { [userId] = { player, amount } } }
	stars = {} :: { [number]: { pos: Vector3, expiresAt: number, landAt: number, taken: boolean } }, -- Shooting Stars: the stars out now, by id
	nextStarAt = 0,
	nextStarId = 0,
	adminStartsAt = nil :: number?, -- admin event: the moment it starts on every server (nil = a normal event)
	sharedRun = nil :: string?, -- admin event on EVERY server: its run id (limits are then shared between servers)
	rainTotal = 0, -- Crate Rain: boxes this event, when the next one falls, which one is golden
	nextBoxAt = 0,
	goldenBox = 0,
	nextRollAt = 0, -- Disco Fever: the next roll for every shop
	plannedDay = nil :: number?, -- the game day the schedule below is for
	plannedAt = nil :: number?, -- server time the next event's warning starts (nil = none left today)
	plannedEventId = nil :: string?,
	headsUpSent = false, -- the early alert for the planned event went out (Config Events.Schedule.HeadsUpSeconds)
	lastEventId = nil :: string?, -- yesterday's event (NoRepeat)
}
local stats: { [number]: Row } = {} -- [userId] = what this player did in the current event
local taken: { [string]: number } = {} -- admin events: "<kind>:<userId>" -> how many this player got this run
local charms: { [any]: number } = {} -- [player] = golden charms (Shooting Stars): memory only, gone when they leave
local quiet = false -- tests (EventCheck): no Workspace attributes, no boxes in the world, no messages to real players
local lastResults = nil

local function info(...)
	if not quiet then -- the tests run hundreds of days: keep Output readable
		log.info(...)
	end
end

local function current()
	return if state.eventId then Events.List[state.eventId] else nil
end

-- ===== Pure helpers (EventCheck tests them) =====

-- Seconds into the day cycle at which the game clock shows `hour` (the cycle starts with Dawn, see Config/DayNight).
function EventService.OffsetOfHour(hour: number): number?
	local t = 0
	for _, seg in DayNight.SEGMENTS do
		for _, h in { hour, hour + 24 } do -- night runs past 24 (18.5 -> 29)
			if h >= seg.from and h < seg.to then
				return t + (h - seg.from) / (seg.to - seg.from) * seg.seconds
			end
		end
		t += seg.seconds
	end
	return nil
end

-- Total seconds an event takes from the first warning second to the Top 3 card.
function EventService.TotalSeconds(def): number
	return def.warningSeconds + def.lengthSeconds + (def.lastOrdersSeconds or 0)
end

-- The range of server times the warning of `def` may start on game day `day`. Day events (the default): from
-- FirstDelaySeconds after the shops open to the latest start that still ends CloseMarginSeconds before closing. Night events
-- (def.when = "night"): from NightDelaySeconds after closing to the latest start that still ends CloseMarginSeconds before the
-- next morning (the end of this day's cycle, 5:00), so the whole event is in night N = this day's night. Returns earliest, latest.
function EventService.DayWindow(day: number, def): (number, number)
	local base = day * Hours.CYCLE_SECONDS
	local open = base + (EventService.OffsetOfHour(Hours.SHOP_OPEN) or 0)
	local close = base + (EventService.OffsetOfHour(Hours.SHOP_CLOSE) or 0)
	if def.when == "night" then
		local morning = base + Hours.CYCLE_SECONDS
		return close + Events.Schedule.NightDelaySeconds, morning - EventService.TotalSeconds(def) - Events.Schedule.CloseMarginSeconds
	end
	if def.needsMarket then -- the Warehouse Market closes before the shops (Lucky Delivery)
		open = math.max(open, base + (EventService.OffsetOfHour(Hours.MARKET_OPEN) or 0))
		close = math.min(close, base + (EventService.OffsetOfHour(Hours.MARKET_CLOSE) or 0))
	end
	local earliest = open + Events.Schedule.FirstDelaySeconds
	local latest = close - EventService.TotalSeconds(def) - Events.Schedule.CloseMarginSeconds
	return earliest, latest
end

-- Is it the right time for `def` to start at game hour `hour`? Day events while the shops are open (and the market, if
-- needsMarket), night events while the shops are closed.
local function rightTime(def, hour: number): boolean
	if def.when == "night" then
		return not Hours.shopOpen(hour)
	end
	return Hours.shopOpen(hour) and (not def.needsMarket or Hours.marketOpen(hour))
end

-- True when the night after game day `day` closes has the robber (same rule as RobberService.IsRobberNight: night N =
-- the night after day N closes, a robber every Robber.EveryNthNight nights). Night events never run then.
function EventService.IsRobberNight(day: number): boolean
	return day % Robber.EveryNthNight == 0
end

-- Don Kritiko's day: every Critic.EveryNthDay-th game day (3, 6, 9...). Sean 2026-11-29: he visits by DAY only (a day event,
-- planned inside shop hours), so a robber that night does not matter (that rule skipped every 6th day).
function EventService.IsCriticDay(day: number): boolean
	return day % Critic.EveryNthDay == 0
end

-- Weighted random event id; never `lastId` again when another event exists (NoRepeat); never a night event when
-- `noNight` (the robber comes that night).
function EventService.PickEvent(random: Random, lastId: string?, noNight: boolean?): string?
	local ids = {}
	for id, def in Events.List do
		if not (noNight and def.when == "night") then
			table.insert(ids, id)
		end
	end
	table.sort(ids) -- fixed order: the same seed gives the same pick
	if Events.Schedule.NoRepeat and #ids > 1 and lastId then
		local index = table.find(ids, lastId)
		if index then
			table.remove(ids, index)
		end
	end
	local total = 0
	for _, id in ids do
		total += Events.List[id].weight
	end
	if total <= 0 then
		return nil
	end
	local roll = random:NextNumber() * total
	for _, id in ids do
		roll -= Events.List[id].weight
		if roll < 0 then
			return id
		end
	end
	return ids[#ids]
end

-- Ranks the rows: highest score first, then the higher count, then name. Rows with nothing (score and count 0) are left out.
function EventService.Rank(rows: { [any]: Row }): { Row }
	local list = {}
	for _, row in rows do
		if row.score > 0 or row.count > 0 then
			table.insert(list, row)
		end
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.name < b.name
	end)
	return list
end

-- ===== State =====

-- Boxes on the ground nobody has taken yet.
local function boxesLeft(): number
	local n = 0
	for _, box in state.boxes do
		if box.dropped and not box.taken then
			n += 1
		end
	end
	return n
end

-- Boxes still waiting to fall.
local function boxesComing(): number
	local n = 0
	for _, box in state.boxes do
		if not box.dropped then
			n += 1
		end
	end
	return n + math.max(0, state.rainTotal - #state.boxes) -- Crate Rain adds its boxes as they fall
end

-- Admin events: counts one reward for this player. false = they have had `max` already. May yield (every-server run).
local function takeOne(player: any, kind: string, max: number): boolean
	local counts, key = taken, `{kind}:{player.UserId}`
	if (counts[key] or 0) >= max then
		return false
	end
	counts[key] = (counts[key] or 0) + 1 -- before the wait: pressing twice can't pass twice
	if state.sharedRun and AdminEventService and not quiet
		and not AdminEventService.Take(state.sharedRun, kind, player.UserId, max) then
		counts[key] = max
		return false
	end
	return true
end

local function giveOneBack(player: any, kind: string, sharedRun: string?, counts: { [string]: number })
	local key = `{kind}:{player.UserId}`
	counts[key] = math.max(0, (counts[key] or 0) - 1)
	if sharedRun and AdminEventService and not quiet then
		AdminEventService.GiveBack(sharedRun, kind, player.UserId)
	end
end

-- Forgets everything that belongs to one event only.
local function clearRun()
	state.hot, state.vip = nil, false
	state.boxes, state.guess, state.stars = {}, nil, {}
	state.adminStartsAt, state.sharedRun, state.rainTotal = nil, nil, 0
	stats = {}
	taken = {}
end

local function publish()
	if quiet then
		return
	end
	local idle = state.phase == "Idle"
	workspace:SetAttribute("EventId", if idle then nil else state.eventId)
	workspace:SetAttribute("EventPhase", if idle then nil else state.phase)
	workspace:SetAttribute("EventPhaseEndsAt", if idle then nil else state.phaseEndsAt)
	workspace:SetAttribute("EventHotCategory", if idle then nil else state.hot)
	workspace:SetAttribute("EventBoxesLeft", if idle or #state.boxes == 0 then nil else boxesLeft())
	workspace:SetAttribute("EventBoxesComing", if idle or #state.boxes == 0 then nil else boxesComing())
	workspace:SetAttribute("EventVip", if idle or not state.vip then nil else true)
	-- Guess the Price: the round on show (the answer only during the reveal)
	local g = if idle then nil else state.guess
	workspace:SetAttribute("EventRound", g and g.round)
	workspace:SetAttribute("EventRoundItem", g and g.itemId)
	workspace:SetAttribute("EventRoundStars", g and g.stars)
	workspace:SetAttribute("EventRoundGolden", if g and g.golden then true else nil)
	workspace:SetAttribute("EventRoundEndsAt", g and g.endsAt)
	workspace:SetAttribute("EventRoundAnswer", if g and g.stage == "reveal" then g.price else nil)
	workspace:SetAttribute("EventRoundWinner", if g and g.stage == "reveal" then g.winner else nil)
	-- The event that is COMING (Sean 2026-12-06, event info cards): set from the heads-up until its warning starts, so clients
	-- can show what it is and how to prepare. EventNextAt = server time it becomes Active (warning start + its warning).
	local nextDef = state.plannedEventId and Events.List[state.plannedEventId]
	local coming = idle and state.headsUpSent and state.plannedAt ~= nil and nextDef ~= nil
	workspace:SetAttribute("EventNextId", if coming then state.plannedEventId else nil)
	workspace:SetAttribute("EventNextAt", if coming and nextDef then state.plannedAt + nextDef.warningSeconds else nil)
end

local function notify(player: any, kind: string, text: string)
	if not quiet and Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

local function eligible(player: any, def): boolean
	local level = DataService.GetValue(player, "level")
	return type(level) == "number" and level >= def.minLevel
end

-- Adds to this player's row of the current event (and shows their running score on the Player attribute EventScore).
local function addScore(player: any, score: number, count: number)
	local userId = player.UserId
	local row = stats[userId]
	if row == nil then
		row = { userId = userId, name = player.DisplayName or player.Name or tostring(userId), score = 0, count = 0 }
		stats[userId] = row
	end
	row.score += score
	row.count += count
	if not quiet and Validate.isPlayer(player) then
		player:SetAttribute("EventScore", row.score)
	end
end

-- Rolls the start time of today's event (or none when today's window has passed).
local function planDay(day: number, now: number)
	state.plannedDay = day
	state.plannedAt = nil
	state.headsUpSent = false
	state.plannedEventId = EventService.PickEvent(rng, state.lastEventId, EventService.IsRobberNight(day))
	-- Critic Day (Sean 2026-11-29): Don Kritiko's visit replaces the random pick every Critic.EveryNthDay-th day (by day)
	if EventService.IsCriticDay(day) and Events.List.CriticVisit then
		state.plannedEventId = "CriticVisit"
	end
	local def = state.plannedEventId and Events.List[state.plannedEventId]
	if def == nil then
		return
	end
	local earliest, latest = EventService.DayWindow(day, def)
	earliest = math.max(earliest, now + 5) -- a server that starts mid-day rolls inside what is left of today
	if latest < earliest then
		info(`day {day}: no time left for an event today`)
		return
	end
	state.plannedAt = rng:NextNumber(earliest, latest)
	info(`day {day}: {state.plannedEventId} warning in {math.floor(state.plannedAt - now)} s`)
end

local function startWarning(eventId: string, now: number, warningSeconds: number?)
	local def = Events.List[eventId]
	clearRun()
	state.eventId = eventId
	state.phase = "Warning"
	state.phaseEndsAt = now + (warningSeconds or def.warningSeconds)
	state.hot = if def.kind == "Rush" and def.hotWishChance and def.hotWishChance > 0
		then Economy.Categories[rng:NextInteger(1, #Economy.Categories)]
		else nil
	-- VIP Rush: a share of Rush Hours are Collectors-only, with no hot category
	state.vip = def.kind == "Rush" and (def.vipChance or 0) > 0 and rng:NextNumber() < def.vipChance
	if state.vip then
		state.hot = nil
	end
	publish()
	info(`{eventId} warning ({math.floor(state.phaseEndsAt - now)} s){if state.hot then ", hot category " .. state.hot else ""}{if state.vip then ", VIP" else ""}`)
end

-- The name on the card: "VIP Rush Hour" for a VIP Rush.
local function eventName(def): string
	return if state.vip and def.vipName then def.vipName else def.name
end

-- ===== Guess the Price =====

-- Item ids of the given rarities, sorted (so a seeded Random picks the same).
local function guessPool(def): { string }
	local ids = {}
	for id, item in Items do
		if item.story ~= true and table.find(def.rarities, item.rarity) then -- never the story lantern (docs/24)
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- Scores the round that just closed: points = 100 minus % off (never below 0) for every guess; the closest guess wins the
-- round (count + 1). Everyone who guessed is told their points.
local function scoreRound(g)
	local bestId, bestOff = nil, math.huge
	for userId, entry in g.guesses do
		local off = math.abs(entry.amount - g.price)
		local points = math.max(0, math.floor(100 - off / g.price * 100 + 0.5))
		addScore(entry.player, points, 0)
		entry.points = points
		if off < bestOff or (off == bestOff and bestId and userId < bestId) then
			bestId, bestOff = userId, off
		end
	end
	g.winner = nil
	if bestId then
		local entry = g.guesses[bestId]
		addScore(entry.player, 0, 1)
		g.winner = `{entry.player.DisplayName or entry.player.Name} ({UiCash(entry.amount)})`
	end
	for _, entry in g.guesses do
		notify(entry.player, "Good", `💰 It was {UiCash(g.price)}! Your guess {UiCash(entry.amount)}: +{entry.points} pts`)
	end
end

-- Moves Guess the Price along: a new round every roundSeconds + revealSeconds from the start of Active; the answer shows
-- for revealSeconds at the end of each round.
local function guessTick(def, now: number)
	local period = def.roundSeconds + def.revealSeconds
	local elapsed = now - state.activeAt
	local round = math.floor(elapsed / period) + 1
	if round > def.rounds then
		round = def.rounds
	end
	local stage = if elapsed - (round - 1) * period < def.roundSeconds then "guess" else "reveal"
	local g = state.guess
	if g == nil or g.round ~= round then
		-- a new round: a random item, stars and maybe Golden; its real sale price (no wish, no shop bonus)
		local pool = guessPool(def)
		local itemId = pool[rng:NextInteger(1, #pool)]
		local stars = rng:NextInteger(1, 3)
		local golden = rng:NextNumber() < (def.goldenChance or 0)
		g = {
			round = round, stage = "guess", itemId = itemId, stars = stars, golden = golden,
			price = math.max(1, Formulas.sellPrice(itemId, stars, golden, false)),
			guesses = {}, endsAt = state.activeAt + (round - 1) * period + def.roundSeconds,
		}
		state.guess = g
		publish()
		info(`guess round {round}: {itemId} {stars}* {if golden then "golden " else ""}= ${g.price}`)
	end
	if stage == "reveal" and g.stage == "guess" then
		g.stage = "reveal"
		g.endsAt = state.activeAt + round * period
		scoreRound(g)
		publish()
	end
end

-- `player` guesses `amount` for the round on show. One guess per round, only while the round is open, a whole number
-- 0..maxGuess. Returns ok, reason (over, closed, already, bad).
function EventService.SubmitGuess(player: any, amount: any, now: number?): (boolean, string?)
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Guess" or state.guess == nil then
		return false, "over"
	end
	local g = state.guess
	if g.stage ~= "guess" or (now or workspace:GetServerTimeNow()) >= g.endsAt then
		return false, "closed"
	end
	if not Validate.isInteger(amount, 0, def.maxGuess) then
		return false, "bad"
	end
	if g.guesses[player.UserId] then
		return false, "already"
	end
	g.guesses[player.UserId] = { player = player, amount = amount }
	return true, nil
end

-- ===== Shooting Stars =====

-- Drops a new star every starEverySeconds near a random open-ground spot, and takes away the ones nobody caught in time.
local function starTick(def, now: number)
	for id, star in state.stars do
		if not star.taken and now >= star.expiresAt then
			state.stars[id] = nil
			if not quiet then
				ShootingStars.Remove(id)
			end
		end
	end
	if now < state.nextStarAt then
		return
	end
	state.nextStarAt = now + def.starEverySeconds
	local spot = Events.List.LostBoxes.spots[rng:NextInteger(1, #Events.List.LostBoxes.spots)]
	local angle = rng:NextNumber() * math.pi * 2
	local distance = rng:NextNumber() * (def.scatterStuds or 0)
	local pos = spot.pos + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	state.nextStarId += 1
	local id = state.nextStarId
	state.stars[id] = { pos = pos, expiresAt = now + def.fallSeconds + def.starLifeSeconds, taken = false, landAt = now + def.fallSeconds }
	if not quiet then
		ShootingStars.Spawn(id, pos, def, function(player: Player, starId: number)
			EventService.CatchStar(player, starId)
		end)
	end
end

-- `player` ran through star `id`: +1 star and +1 golden charm (up to maxCharms). Returns ok, reason (over, gone, falling).
function EventService.CatchStar(player: any, id: number, now: number?): (boolean, string?)
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Stars" then
		return false, "over"
	end
	local star = state.stars[id]
	if star == nil or star.taken then
		return false, "gone"
	end
	if (now or workspace:GetServerTimeNow()) < star.landAt then
		return false, "falling"
	end
	star.taken = true
	state.stars[id] = nil
	if not quiet then
		ShootingStars.Remove(id)
	end
	addScore(player, 1, 0)
	local before = charms[player] or 0
	charms[player] = math.min(def.maxCharms or 5, before + 1)
	if not quiet and Validate.isPlayer(player) then
		player:SetAttribute("GoldenCharms", charms[player])
	end
	if charms[player] > before then
		notify(player, "Good", `🌠 Golden charm! Your next {charms[player]} crate{if charms[player] == 1 then "" else "s"} get double Golden chance.`)
	end
	return true, nil
end

-- Used by ShipmentService when a crate arrives at this player's delivery spot: uses one golden charm (if any) and returns the
-- Golden chance multiplier for that crate (1 = no charm).
function EventService.CharmMultiplier(player: any): number
	return if (charms[player] or 0) > 0 then Events.List.ShootingStars.goldenMult or 2 else 1
end

function EventService.UseCharm(player: any): number
	local n = charms[player] or 0
	if n <= 0 then
		return 1
	end
	charms[player] = n - 1
	if not quiet and Validate.isPlayer(player) then
		player:SetAttribute("GoldenCharms", if n - 1 > 0 then n - 1 else nil)
	end
	notify(player, "Delivery", "🌠 A golden charm glows on this crate: double Golden chance!")
	return Events.List.ShootingStars.goldenMult or 2
end

-- How many golden charms this player has (tests, UI).
function EventService.Charms(player: any): number
	return charms[player] or 0
end

local function shuffled(list: { any }): { any }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- Lost Boxes: one box per crate in the config, each at a different random spot, falling one by one in a random order
-- (so the best crate isn't always the last one) every dropIntervalSeconds from the start of the event.
local function planBoxes(def, now: number)
	local spots = shuffled(def.spots)
	state.boxes = {}
	for i, crateId in def.crates do
		if spots[i] == nil or Crates[crateId] == nil then
			break
		end
		table.insert(state.boxes, {
			index = i, crateId = crateId, spot = spots[i].pos, spotName = spots[i].name, taken = false,
			dropAt = now, dropped = false, landAt = math.huge,
		})
	end
	for order, box in shuffled(state.boxes) do
		box.dropAt = now + (order - 1) * (def.dropIntervalSeconds or 0)
	end
	-- Golden Box: a few random boxes are golden (gold beam, sparkles, a Time Capsule inside)
	for i, box in shuffled(state.boxes) do
		box.golden = i <= (def.goldenBoxes or 0)
	end
end

-- Drops every box whose time has come: it falls in the world, and everyone hears where.
local function dropDue(def, now: number)
	local changed = false
	for _, box in state.boxes do
		if not box.dropped and now >= box.dropAt then
			box.dropped = true
			box.landAt = now + (def.fallSeconds or 0)
			changed = true
			if not quiet then
				LostBoxes.Drop(box, def, function(player: Player, index: number)
					EventService.ClaimLostBox(player, index)
				end)
				local crate = Crates[box.crateId]
				local what = if box.golden then `✨ A GOLDEN {crate.name}` else `📦 A lost {crate.name}`
				for _, player in Players:GetPlayers() do
					Remotes.Notify:FireClient(player, "Delivery", `{what} is falling {box.spotName}!`)
				end
			end
			info(`lost box {box.index} ({box.crateId}) falls {box.spotName}`)
		end
	end
	if changed then
		publish()
	end
end

-- ===== Crate Rain (admin event) =====

local function rollCrate(def): string
	local total = 0
	for _, entry in def.crateWeights do
		total += entry[2]
	end
	local roll = rng:NextNumber() * total
	for _, entry in def.crateWeights do
		roll -= entry[2]
		if roll < 0 then
			return entry[1]
		end
	end
	return def.crateWeights[1][1]
end

-- Drops the next box when its time has come: at most maxOut lie around, each at a spot of its own.
local function rainTick(def, now: number)
	if now < state.nextBoxAt or #state.boxes >= state.rainTotal or boxesLeft() >= def.maxOut then
		return
	end
	local free = {}
	for _, spot in def.spots do
		local used = false
		for _, box in state.boxes do
			used = used or (not box.taken and box.spot == spot.pos)
		end
		if not used then
			table.insert(free, spot)
		end
	end
	if #free == 0 then
		return
	end
	state.nextBoxAt = now + def.dropIntervalSeconds
	local spot = free[rng:NextInteger(1, #free)]
	local index = #state.boxes + 1
	local box = {
		index = index, crateId = rollCrate(def), spot = spot.pos, spotName = spot.name, taken = false, dropAt = now, dropped = true,
		landAt = now + def.fallSeconds, golden = index == state.goldenBox,
	}
	table.insert(state.boxes, box)
	if not quiet then
		LostBoxes.Drop(box, def, function(player: Player, boxIndex: number)
			EventService.ClaimLostBox(player, boxIndex)
		end)
		if box.golden then
			for _, player in Players:GetPlayers() do
				Remotes.Notify:FireClient(player, "Delivery", `✨ A GOLDEN box is falling {box.spotName}!`)
			end
		end
	end
	publish()
end

-- ===== Disco Fever (admin event) =====

-- One roll for one shop: maybe one item on show turns Disco. `random` = tests pass their own. Returns the uid or nil.
function EventService.RollDisco(player: any, random: Random?): string?
	local def = current()
	if def == nil or def.kind ~= "Disco" or state.phase ~= "Active" or not eligible(player, def) then
		return nil
	end
	local dice = random or rng
	if (taken[`disco:{player.UserId}`] or 0) >= def.maxPerPlayer or dice:NextNumber() >= def.chance then
		return nil
	end
	local uid = DiscoFever.Pick(DataService.GetValue(player, "inventory") or {}, def.mutation, dice, function(item)
		return DisplayService.IsReservedAt(player, item.slot)
	end)
	if uid == nil then
		return nil
	end
	local runId, sharedRun, counts = state.runId, state.sharedRun, taken
	if not takeOne(player, "disco", def.maxPerPlayer) then
		return nil
	end
	-- takeOne may have waited: the item could be sold or taken down by now, or the event over
	local item = InventoryService.Get(player, uid)
	if state.runId ~= runId or state.phase ~= "Active" or not DiscoFever.CanTurn(item, def.mutation)
		or not InventoryService.Update(player, uid, { mutation = def.mutation }) then
		giveOneBack(player, "disco", sharedRun, counts)
		return nil
	end
	DisplayService.SyncSlots(player)
	addScore(player, 1, 0)
	local mutation = Mutations.BY_ID[def.mutation]
	local itemDef = Items[item.itemId]
	notify(player, "Good", `{mutation.icon} Your {itemDef and itemDef.name or item.itemId} turned {mutation.prefix}! It sells for x{mutation.mult} now.`)
	info(`{player.Name}: {item.itemId} turned {def.mutation}`)
	return uid
end

local function discoTick(def, now: number)
	if now < state.nextRollAt then
		return
	end
	state.nextRollAt = now + def.rollSeconds
	for _, player in (if quiet then {} else Players:GetPlayers()) do
		if DataService.IsLoaded(player) then
			task.spawn(function()
				local ok, err = pcall(EventService.RollDisco, player)
				if not ok then
					log.warn("disco roll failed:", tostring(err))
				end
			end)
		end
	end
end

local function startActive(now: number)
	local def = current()
	state.runId += 1
	state.phase = "Active"
	-- an admin event ends at the same moment everywhere, also on a server that heard about it late
	state.phaseEndsAt = (if state.adminStartsAt then math.min(now, state.adminStartsAt) else now) + def.lengthSeconds
	state.activeAt = now
	state.nextStarAt = now -- Shooting Stars: the first star falls straight away
	if def.kind == "LostBoxes" then
		planBoxes(def, now)
	elseif def.kind == "CrateRain" then
		state.rainTotal = math.clamp(#Players:GetPlayers() * def.boxesPerPlayer, def.minBoxes, def.maxBoxes)
		state.goldenBox = if def.goldenBoxes > 0 then rng:NextInteger(2, math.ceil(state.rainTotal * 0.7)) else 0 -- never among the last ones
		state.nextBoxAt = now
	elseif def.kind == "Disco" then
		state.nextRollAt = now + def.firstRollSeconds
	end
	publish()
	if def.kind == "LostBoxes" then
		dropDue(def, now) -- the first box falls straight away
	elseif def.kind == "CrateRain" then
		rainTick(def, now)
	elseif def.kind == "Guess" then
		guessTick(def, now) -- round 1 shows straight away
	elseif def.kind == "Stars" then
		starTick(def, now)
	elseif def.kind == "Critic" and CriticService and not quiet then
		CriticService.StartTour(state.runId) -- Don Kritiko walks shop to shop (his scores come back through RecordCritic)
	end
	-- events that speed up customers (Rush Hour, Cashier Challenge): the next arrival comes soon, not after the normal (long)
	-- wait that was already running
	if def.spawnMult and CustomerService and CustomerService.HurryArrivals then
		for _, player in Players:GetPlayers() do
			if DataService.IsLoaded(player) and eligible(player, def) then
				CustomerService.HurryArrivals(player, 2)
			end
		end
	end
	info(`{state.eventId} started (run {state.runId}){if #state.boxes > 0 then ", " .. #state.boxes .. " boxes to drop" else ""}`)
end

local function startLastOrders(now: number)
	state.phase = "LastOrders"
	state.phaseEndsAt = now + (current().lastOrdersSeconds or 0)
	publish()
end

-- The end: the Top 3 card for everyone (each with their own row), then back to Idle.
local function finish()
	local def = current()
	if not quiet then
		LostBoxes.Clear() -- boxes nobody grabbed vanish
		ShootingStars.Clear() -- stars nobody caught fade
	end
	if def.kind == "Guess" and state.guess and state.guess.stage == "guess" then
		state.guess.stage = "reveal" -- the last round closes with the event (normally it is already revealed)
		scoreRound(state.guess)
	end
	local ranked = EventService.Rank(stats)
	local top = {}
	for i = 1, math.min(Events.TopCount, #ranked) do
		local row = ranked[i]
		table.insert(top, { userId = row.userId, name = row.name, score = row.score, count = row.count })
	end
	lastResults = { top = top, ranked = ranked }
	-- XP prizes (Sean, Ace OK 2026-11-29): Economy.EventXp for the Top 3, EventXpTakingPart for everyone else who scored
	local xpFor: { [number]: number } = {}
	for rank, row in ranked do
		xpFor[row.userId] = Economy.EventXp[rank] or Economy.EventXpTakingPart or 0
	end
	lastResults.xp = xpFor
	for _, player in (if quiet then {} else Players:GetPlayers()) do
		local you = nil
		for rank, row in ranked do
			if row.userId == player.UserId then
				you = { rank = rank, score = row.score, count = row.count, xp = xpFor[row.userId] }
				break
			end
		end
		if you and you.xp > 0 and EconomyService.AddXp then
			local okXp, err = pcall(EconomyService.AddXp, player, you.xp)
			if not okXp then
				log.warn("event XP failed:", tostring(err))
			end
		end
		player:SetAttribute("EventScore", nil)
		player:SetAttribute("CriticStars", nil)
		Remotes.EventEnded:FireClient(player, {
			eventId = state.eventId,
			name = eventName(def),
			hotCategory = state.hot,
			top = top,
			you = you,
		})
	end
	if def.kind == "Critic" and CriticService and not quiet then
		local okChoice, err = pcall(CriticService.TourEnded, ranked[1] and ranked[1].userId) -- the best shop: Critic's Choice
		if not okChoice then
			log.warn("Critic's Choice failed:", tostring(err))
		end
	end
	info(`{state.eventId} ended: {#ranked} player(s) scored`)
	state.lastEventId = state.eventId
	state.phase = "Idle"
	state.eventId = nil
	clearRun()
	publish()
end

-- One step of the schedule (Start calls it every second; tests call it with their own `now`).
-- Robber night heads-up (Config/Events.RobberHeadsUp): on a robber night, as the shops close, everyone gets a toast and the
-- Workspace attribute RobberNightUntil (server time) shows the "ROBBER NIGHT" chip until then. RobberService is not touched:
-- this uses the same rule (IsRobberNight). Returns true when the heads-up was sent by this call.
local robberNoticeDay: number? = nil
function EventService.RobberHeadsUp(now: number): boolean
	local day = Hours.dayAt(now)
	if not EventService.IsRobberNight(day) or robberNoticeDay == day then
		return false
	end
	local closeAt = day * Hours.CYCLE_SECONDS + (EventService.OffsetOfHour(Hours.SHOP_CLOSE) or 0)
	local untilAt = closeAt + Events.RobberHeadsUp.showSeconds
	if now < closeAt or now >= untilAt then
		return false
	end
	robberNoticeDay = day
	if not quiet then
		workspace:SetAttribute("RobberNightUntil", untilAt)
		for _, player in Players:GetPlayers() do
			Remotes.Notify:FireClient(player, "Warning", Events.RobberHeadsUp.text)
		end
	end
	info(`robber night {day}: heads-up sent`)
	return true
end

-- Early alert for today's planned event (Sean, 2026-11-29: alerts rather than an all-day countdown). A day event: "X is coming
-- in about N minutes!" HeadsUpSeconds before its warning (skipped if less than a minute is left: the warning chip is about to
-- show anyway). A night event: "Tonight: X!" once the shops have closed. Returns the text sent (tests), or nil.
function EventService.EventHeadsUp(now: number): string?
	if state.phase ~= "Idle" or state.headsUpSent or state.plannedAt == nil or state.plannedEventId == nil then
		return nil
	end
	local def = Events.List[state.plannedEventId]
	if def == nil then
		return nil
	end
	local text
	if def.when == "night" then
		local closeAt = (state.plannedDay or Hours.dayAt(now)) * Hours.CYCLE_SECONDS + (EventService.OffsetOfHour(Hours.SHOP_CLOSE) or 0)
		if now < closeAt then
			return nil
		end
		text = `🌙 Tonight: {def.icon} {def.name}! It starts soon.`
	else
		local left = state.plannedAt - now
		if left > (Events.Schedule.HeadsUpSeconds or 180) then
			return nil
		end
		state.headsUpSent = true
		if left < 60 then
			return nil
		end
		local minutes = math.floor(left / 60 + 0.5)
		text = `{def.icon} {def.name} is coming in about {minutes} minute{if minutes == 1 then "" else "s"}!`
	end
	state.headsUpSent = true
	publish() -- EventNextId / EventNextAt: clients show the "coming" info card
	if not quiet then
		for _, player in Players:GetPlayers() do
			Remotes.Notify:FireClient(player, "Event", text) -- the "Event" toast + chime (Config/Notifications KINDS.Event)
		end
	end
	info("heads-up:", text)
	return text
end

function EventService.Tick(now: number)
	EventService.RobberHeadsUp(now)
	EventService.EventHeadsUp(now)
	if state.phase == "Idle" then
		local day = Hours.dayAt(now)
		if state.plannedDay ~= day then
			planDay(day, now)
		end
		if state.plannedAt and now >= state.plannedAt then
			local eventId = state.plannedEventId
			state.plannedAt = nil
			-- day events only while the shops are open, night events only while they are closed
			local def = eventId and Events.List[eventId]
			if def and rightTime(def, Hours.hourAt(now)) then
				startWarning(eventId, now)
			end
		end
	else
		if state.phase == "Active" then
			local kind = current().kind
			if kind == "LostBoxes" then
				dropDue(current(), now)
			elseif kind == "Guess" then
				guessTick(current(), now)
			elseif kind == "Stars" then
				starTick(current(), now)
			elseif kind == "CrateRain" then
				rainTick(current(), now)
			elseif kind == "Disco" then
				discoTick(current(), now)
			elseif kind == "Critic" and CriticService and CriticService.TourDone(state.runId) then
				state.phaseEndsAt = now -- every shop is judged: straight to the results
			end
		end
		if now < state.phaseEndsAt then
			return
		end
		if state.phase == "Warning" then
			startActive(now)
		elseif state.phase == "Active" and (current().lastOrdersSeconds or 0) > 0 then
			startLastOrders(now)
		else -- Active without last orders, or LastOrders
			finish()
		end
	end
end

-- ===== Don Kritiko (used by CriticService) =====

-- His verdict for one shop: score = his points out of 100, count = his stars. Only during his visit (Active). Returns true if counted.
function EventService.RecordCritic(player: any, score: number, stars: number): boolean
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Critic" then
		return false
	end
	addScore(player, math.max(0, math.floor(score)), math.clamp(math.floor(stars), 1, 5))
	if not quiet and Validate.isPlayer(player) then
		player:SetAttribute("CriticStars", math.clamp(math.floor(stars), 1, 5))
	end
	return true
end

-- ===== Rush Hour + Cashier Challenge (used by CustomerService) =====

-- What the running event changes for this shop's customers right now, or nil (no event that speeds customers up (Rush Hour,
-- Cashier Challenge), not the Active part, or the owner's level is too low).
-- { runId, spawnMult, extraCustomers, hotCategory, hotWishChance }
function EventService.CustomerMods(player: any)
	local def = current()
	if state.phase ~= "Active" or def == nil or def.spawnMult == nil or not eligible(player, def) then
		return nil
	end
	return {
		runId = state.runId,
		spawnMult = def.spawnMult,
		extraCustomers = def.extraCustomers or 0,
		hotCategory = state.hot, -- Rush Hour only (nil otherwise)
		hotWishChance = def.hotWishChance or 0,
		typeId = if state.vip then def.vipType else nil, -- VIP Rush: every customer is this type (a Collector)
	}
end

-- A rush customer (it carries `runId`) paid `total` (price + bonus + tip) for an item of `category` whose sale price was
-- `price`. Counts it for the Top 3 and pays the hot-category bonus. Returns the bonus paid (0 if none or not counted).
function EventService.RecordSale(player: any, runId: number, total: number, price: number, category: string?): number
	local def = current()
	if def == nil or def.kind ~= "Rush" or runId ~= state.runId or (state.phase ~= "Active" and state.phase ~= "LastOrders") then
		return 0 -- a customer of an earlier event, or the card has already been shown
	end
	local bonus = 0
	local fraction, label = 0, nil
	if state.vip and (def.vipBonus or 0) > 0 then
		fraction, label = def.vipBonus, "⭐ VIP bonus!" -- every sale of a VIP Rush
	elseif def.hotBonus and def.hotBonus > 0 and category ~= nil and category == state.hot then
		fraction, label = def.hotBonus, "🔥 Hot item bonus!"
	end
	if fraction > 0 then
		bonus = math.max(1, math.floor(price * fraction + 0.5))
		if EconomyService.AddCash(player, bonus, "Sale") then
			notify(player, "Sale", `{label} +${bonus}`)
		else
			bonus = 0
		end
	end
	addScore(player, math.max(0, math.floor(total)) + bonus, 1)
	return bonus
end

-- ===== Restoration Contest (used by RestorationService) =====

-- RestorationService accepted a restoration step with this `score` (0-100, already clamped there); `finished` = it was the
-- item's last step. During the contest it counts: points += score, items += 1 when finished. Returns the points added.
function EventService.RecordRestoreStep(player: any, score: number, finished: boolean): number
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Contest" or not eligible(player, def) then
		return 0
	end
	if type(score) ~= "number" or score ~= score then
		return 0
	end
	local points = math.clamp(math.floor(score + 0.5), 0, 100)
	addScore(player, points, if finished then 1 else 0)
	return points
end

-- ===== Cashier Challenge (used by CashierService) =====

-- A till checkout finished with this `mood` (CashierService.Judge: Delighted = super fast right change, Happy = right first try,
-- Upset = right after a mistake, Angry = too many mistakes). Scores Config tillPoints + 1 served. Returns the points added.
function EventService.RecordTill(player: any, mood: string): number
	local def = current()
	if def == nil or def.kind ~= "Cashier" or (state.phase ~= "Active" and state.phase ~= "LastOrders") or not eligible(player, def) then
		return 0
	end
	local points = (def.tillPoints or {})[mood]
	if type(points) ~= "number" then
		return 0
	end
	addScore(player, points, 1)
	return points
end

-- ===== Lucky Delivery (used by ShipmentService) =====

-- Multiplier for the Rare-and-up odds of a crate this player buys right now (1 = normal). Only during Lucky Delivery.
function EventService.CrateLuck(player: any): number
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Lucky" or not eligible(player, def) then
		return 1
	end
	return def.rareMult or 1
end

-- A lucky crate was bought: `rares` of its items are Rare or better. Scores rares + 1 crate.
function EventService.RecordCrate(player: any, rares: number)
	local def = current()
	if state.phase ~= "Active" or def == nil or def.kind ~= "Lucky" then
		return
	end
	addScore(player, math.max(0, math.floor(rares)), 1)
	if rares > 0 then
		notify(player, "Delivery", `🍀 Lucky! {rares} Rare-or-better find{if rares == 1 then "" else "s"} in that crate!`)
	end
end

-- ===== Lost Boxes (used by Server/Events/LostBoxes when someone presses Grab) =====

-- `player` grabbed box `index`. First come first served, once it has landed; with respectCrateLevel the crate's level is
-- required; the "clear the delivery spot" rule applies (ShipmentService.GrantCrate). `now` = server time (tests pass their own).
-- Returns ok, reason (over, gone, falling, level, tooManyBoxes, ...).
function EventService.ClaimLostBox(player: any, index: number, now: number?): (boolean, string?)
	local def = current()
	if state.phase ~= "Active" or def == nil or (def.kind ~= "LostBoxes" and def.kind ~= "CrateRain") then
		return false, "over"
	end
	local box = state.boxes[index]
	if box == nil or box.taken then
		return false, "gone"
	end
	if not box.dropped or (now or workspace:GetServerTimeNow()) < box.landAt then
		return false, "falling" -- not on the ground yet (the prompt only shows once it has landed)
	end
	local crate = Crates[box.crateId]
	if def.respectCrateLevel then
		local level = DataService.GetValue(player, "level")
		if type(level) ~= "number" or level < crate.requiredLevel then
			notify(player, "Problem", `📦 You need level {crate.requiredLevel} for the {crate.name}. Leave it for someone else!`)
			return false, "level"
		end
	end
	-- taken BEFORE granting (no yield in between): two players pressing at once can't both get it
	box.taken = true
	local sharedRun, counts = state.sharedRun, taken
	if def.maxPerPlayer then -- Crate Rain: a few each, so everyone gets some
		local runId = state.runId
		if ShipmentService.DeliveriesLocked and ShipmentService.DeliveriesLocked(player) then -- before counting: costs them nothing
			box.taken = false
			notify(player, "Warning", "📦 Your delivery spot is full! Open ALL your boxes, then come back for this one.")
			return false, "tooManyBoxes"
		end
		if not takeOne(player, "box", def.maxPerPlayer) then
			box.taken = false
			notify(player, "Problem", `📦 {def.maxPerPlayer} crates each! Leave the rest for the others.`)
			return false, "limit"
		end
		if state.runId ~= runId or state.phase ~= "Active" then -- takeOne may have waited past the end
			giveOneBack(player, "box", sharedRun, counts)
			return false, "over"
		end
	end
	local ok, reason, uids = ShipmentService.GrantCrate(player, box.crateId)
	if not ok then
		box.taken = false
		if def.maxPerPlayer then
			giveOneBack(player, "box", sharedRun, counts)
		end
		if reason == "tooManyBoxes" then
			notify(player, "Warning", "📦 Your delivery spot is full! Open ALL your boxes, then come back for this one.")
		end
		return false, reason
	end
	addScore(player, 1, 0)
	if box.golden and uids then
		-- the Golden Box always holds a Time Capsule: force the capsule's chance roll, then roll the bonus items normally
		local real = Random.new()
		local first = true
		local forced = {
			NextNumber = function(_, a: number?, b: number?)
				if first then
					first = false
					return 0
				end
				return if a and b then real:NextNumber(a, b) else real:NextNumber()
			end,
			NextInteger = function(_, a: number, b: number)
				return real:NextInteger(a, b)
			end,
		}
		local okCapsule, err = pcall(ShipmentService.MaybeAddTimeCapsule, player, box.crateId, uids, forced)
		if not okCapsule then
			log.warn("golden box capsule failed:", tostring(err))
		end
	end
	if not quiet then
		LostBoxes.Remove(index)
		local name = if Validate.isPlayer(player) then player.DisplayName else tostring(player.Name)
		if box.golden or def.kind == "LostBoxes" then -- Crate Rain has too many boxes to announce each one
			Remotes.Announcement:FireAllClients(if box.golden then `✨ {name} found the GOLDEN {crate.name}, with a Time Capsule inside!`
				else `📦 {name} found the lost {crate.name}!`, if box.golden then "Legendary" else "Rare")
		end
	end
	-- (GrantCrate already tells the finder "<crate> delivered!"; everyone else sees the announcement above)
	publish()
	info(`{player.Name} grabbed lost box {index} ({box.crateId}), {boxesLeft()} left`)
	return true, nil
end

-- ===== Testing (DevTools) =====

-- Starts `eventId`'s warning right now (optionally shorter), whatever the time. Returns ok, reason.
function EventService.StartNow(eventId: string, warningSeconds: number?): (boolean, string?)
	if Events.List[eventId] == nil then
		return false, "unknown event"
	end
	-- Don Kritiko only visits while the shops are open (Sean 2026-11-29), even when started by hand (DevTools / admin)
	if Events.List[eventId].kind == "Critic" and not Hours.shopOpen(Hours.now()) then
		return false, "Don Kritiko only visits while the shops are open (daytime)"
	end
	if Events.List[eventId].adminOnly then
		return EventService.StartAdmin(eventId, workspace:GetServerTimeNow() + (warningSeconds or Events.List[eventId].warningSeconds))
	end
	if state.phase ~= "Idle" then
		return false, "an event is already running"
	end
	startWarning(eventId, workspace:GetServerTimeNow(), warningSeconds)
	return true, nil
end

-- An admin event (Config adminOnly) that starts at server time `startsAt`; `sharedRun` = its run id when it runs on every server.
-- It goes before a mini event: one in its warning is called off, a running one ends now with its results. Don Kritiko's visit and
-- another admin event are never interrupted. `now` = tests. Returns ok, reason ("unknown" | "critic" | "adminRunning").
function EventService.StartAdmin(eventId: string, startsAt: number, sharedRun: string?, now: number?): (boolean, string?)
	local def = Events.List[eventId]
	if def == nil or not def.adminOnly then
		return false, "unknown"
	end
	local running = current()
	if state.phase ~= "Idle" and running then
		if running.kind == "Critic" then
			return false, "critic"
		elseif running.adminOnly then
			return false, "adminRunning"
		end
		EventService.EndNow()
	end
	local time = now or workspace:GetServerTimeNow()
	startWarning(eventId, time, math.max(0, startsAt - time))
	state.adminStartsAt = startsAt
	state.sharedRun = sharedRun
	return true, nil
end

-- Admin panel (Sean 2026-12-06): ends the running event now. In its warning it is simply called off (nobody scored yet);
-- once started it ends normally (Top 3 card + XP for what players did so far). Don Kritiko's tour is not cut short.
function EventService.EndNow(): (boolean, string?)
	if state.phase == "Idle" then
		return false, "no event is running"
	end
	local def = current()
	if state.phase == "Warning" then
		info(`{state.eventId} called off in its warning`)
		state.phase = "Idle"
		state.eventId = nil
		clearRun()
		publish()
		return true, nil
	end
	if def and def.kind == "Critic" then
		return false, "Don Kritiko's tour can't be cut short"
	end
	finish()
	return true, nil
end

-- Tests (EventCheck works on its own CLONE of this module): a copy of the state, the last Top 3, and a reset with a seeded
-- Random and quiet mode.
function EventService._state()
	return table.clone(state), table.clone(stats)
end
function EventService._lastResults()
	return lastResults
end
function EventService._reset(random: Random?, isQuiet: boolean?)
	rng = random or Random.new()
	quiet = isQuiet == true
	lastResults = nil
	state.phase, state.eventId = "Idle", nil
	clearRun()
	state.headsUpSent = false
	state.plannedDay, state.plannedAt, state.plannedEventId, state.lastEventId = nil, nil, nil, nil
	charms = {}
	robberNoticeDay = nil
end

-- Tests: force the next Rush Hour to be (or not be) a VIP Rush.
function EventService._setVip(on: boolean)
	state.vip = on
	if on then
		state.hot = nil
	end
end

function EventService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	CustomerService = services.CustomerService
	ShipmentService = services.ShipmentService
	CriticService = services.CriticService
	InventoryService = services.InventoryService
	DisplayService = services.DisplayService
	AdminEventService = services.AdminEventService
	log.info("Init")
end

function EventService.Start()
	LostBoxes.Clear() -- nothing left over in Studio from an earlier run
	ShootingStars.Clear()
	publish()
	-- Guess the Price: a player's guess for the round on show (validated in SubmitGuess: type, range, one per round, open round)
	Remotes.RequestGuessPrice.OnServerEvent:Connect(function(player, amount, ...)
		local def = current()
		local valid = select("#", ...) == 0 and def ~= nil and def.kind == "Guess"
			and Validate.isInteger(amount, 0, def.maxGuess)
		if not RemoteGuard.allow(player, "RequestGuessPrice", 2, valid) then
			return
		end
		local ok, reason = EventService.SubmitGuess(player, amount)
		if ok then
			notify(player, "Good", `💰 Guess locked in: {UiCash(amount)}`)
		elseif reason == "already" then
			notify(player, "Problem", "You already guessed this round. Wait for the next one!")
		elseif reason == "bad" then
			notify(player, "Problem", "Type a whole number of dollars.")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		charms[player] = nil -- golden charms are memory only
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(EventService.Tick, workspace:GetServerTimeNow())
			if not ok then
				log.warn("tick failed:", tostring(err))
			end
		end
	end)
	log.info("Start")
end

return EventService
