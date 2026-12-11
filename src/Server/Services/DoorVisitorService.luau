-- DoorVisitorService.luau (ServerScriptService.Server.Services.DoorVisitorService)
-- Purpose: the carolers (docs/21 section 3.3). In the Pasko season, late in the game afternoon, the town kids (Bunso, Totoy and a
-- friend) go and sing at the door of one shop whose owner is home: once per shop per game day, one shop at a time (the same kids
-- are missing from the park meanwhile). The owner chooses: a little pamasko, a bigger one, a dusty Common / Uncommon find they
-- don't need, or "Pasensya na po" (no penalty, ever). Giving earns Bayanihan points (BayanihanService).
-- The carolers themselves are drawn on every client (DoorVisitorController) from Workspace attributes: CarolersOut (plot name),
-- CarolersVisit (visit id), CarolersOwner (user id), CarolersAnswer (the choice, once answered). Nothing else is sent.
-- Owner: Dev 1 (Ace), built by Claude 2026-12-08. Depends on: DataService, EconomyService, InventoryService, BayanihanService,
-- PlotService (GetPlot), Shared.Hours, Config.Bayanihan / Seasons / Items, Lib.StolenItems, Remotes.RequestDoorVisitorChoice.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local StolenItems = require(script.Parent.Parent.Lib.StolenItems)
local TownNews = require(script.Parent.Parent.Lib.TownNews)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Hours = require(ReplicatedStorage.Shared.Hours)
local Bayanihan = require(ReplicatedStorage.Shared.Config.Bayanihan)
local Seasons = require(ReplicatedStorage.Shared.Config.Seasons)
local Items = require(ReplicatedStorage.Shared.Config.Items)

local DoorVisitorService = {}
local DEBUG = RunService:IsStudio()
local log = Log.new("DoorVisitorService", DEBUG)

local DataService, EconomyService, InventoryService, BayanihanService, PlotService
local visited: { [number]: number } = {} -- [userId] = the game day they were last visited
local current: { id: string, owner: Player, plot: Model, started: number, answered: boolean }? = nil
local nextVisitAt = 0
local visitCount = 0
local rng = Random.new()

local CHOICES = { Small = true, Big = true, Item = true, Decline = true }

local function notify(player: Player, text: string)
	Remotes.Notify:FireClient(player, "Info", text)
end

local function inSeason(): boolean
	local override = if RunService:IsStudio() then Workspace:GetAttribute("SeasonOverride") else nil
	return Seasons.activeNow(if type(override) == "string" then override else nil)[Bayanihan.Season] == true
end

local function doorOf(plot: Model): Vector3?
	local path = plot:FindFirstChild("CustomerPath")
	local door = path and path:FindFirstChild("Door")
	return if door and door:IsA("BasePart") then door.Position else nil
end

-- The cash gift for this player and tier (also shown on their card: Config.Bayanihan BaseCash + level x PerLevel, x mult).
function DoorVisitorService.GiftCash(player: Player, tierId: string): (number?, number?)
	for _, tier in Bayanihan.Tiers do
		if tier.id == tierId then
			local level = EconomyService.GetLevel(player) or 1
			return (Bayanihan.BaseCash + level * Bayanihan.PerLevel) * tier.mult, tier.points
		end
	end
	return nil, nil
end

-- The find that would be given: the cheapest Dirty, non-golden, not-stolen Common / Uncommon item. nil if none.
function DoorVisitorService.ItemToGive(player: Player): (string?, string?)
	local inventory = DataService.GetValue(player, "inventory")
	local bestUid, bestId, bestValue = nil, nil, math.huge
	for uid, item in (if type(inventory) == "table" then inventory else {}) do
		local def = Items[item.itemId]
		if def and item.state == "Dirty" and not item.golden and Bayanihan.ItemRarities[def.rarity]
			and not StolenItems.Is(player, uid) and def.baseValue < bestValue then
			bestUid, bestId, bestValue = uid, item.itemId, def.baseValue
		end
	end
	return bestUid, bestId
end

local function endVisit(why: string)
	if current then
		log.info(`carolers leave {current.plot.Name} ({why})`)
	end
	current = nil
	Workspace:SetAttribute("CarolersOut", nil)
	Workspace:SetAttribute("CarolersVisit", nil)
	Workspace:SetAttribute("CarolersOwner", nil)
	Workspace:SetAttribute("CarolersAnswer", nil)
	nextVisitAt = os.clock() + Bayanihan.VisitGap
end

local function ownerHome(player: Player, plot: Model): boolean
	local door = doorOf(plot)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return door ~= nil and root ~= nil and root:IsA("BasePart") and (root.Position - door).Magnitude <= Bayanihan.OwnerRange
end

local function tryStartVisit(only: Player?)
	local hour = Hours.now()
	if only == nil and (not inSeason() or hour < Bayanihan.VisitHours[1] or hour > Bayanihan.VisitHours[2] or not Hours.shopOpen(hour)) then
		return
	end
	local day = Hours.dayAt(Workspace:GetServerTimeNow())
	local candidates = {}
	for _, player in Players:GetPlayers() do
		local plot = PlotService.GetPlot(player)
		local wanted = plot ~= nil and (if only then player == only else visited[player.UserId] ~= day and ownerHome(player, plot))
		-- never during the new-player intro or tutorial (docs/24): a donation card in a new player's first minutes is noise
		-- (and it would land on top of the cutscene / the tutorial guide)
		local newPlayer = DataService.GetValue(player, "intro.done") == false or DataService.GetValue(player, "tutorial.done") == false
		if plot and wanted and DataService.IsLoaded(player) and not newPlayer then
			table.insert(candidates, { player = player, plot = plot })
		end
	end
	if #candidates == 0 then
		return
	end
	local pick = candidates[rng:NextInteger(1, #candidates)]
	visited[pick.player.UserId] = day
	visitCount += 1
	current = { id = `{visitCount}-{pick.player.UserId}`, owner = pick.player, plot = pick.plot, started = os.clock(), answered = false }
	Workspace:SetAttribute("CarolersVisit", current.id)
	Workspace:SetAttribute("CarolersOwner", pick.player.UserId)
	Workspace:SetAttribute("CarolersOut", pick.plot.Name) -- last: clients start drawing when this one changes
	log.info(`carolers go to {pick.plot.Name} ({pick.player.Name}), game day {day}`)
end

local function answer(player: Player, choice: string)
	local visit = current :: any
	local points, thanks = 0, nil
	if choice == "Small" or choice == "Big" then
		local amount, tierPoints = DoorVisitorService.GiftCash(player, choice)
		if amount == nil or not EconomyService.Spend(player, amount, "Carolers") then
			notify(player, "You don't have enough cash for that pamasko. It's okay, you can just say thank you!")
			return
		end
		points = tierPoints or 0
		thanks = `🎶 You gave ${amount} pamasko. "Salamat po! Maligayang Pasko!"`
	elseif choice == "Item" then
		local uid, itemId = DoorVisitorService.ItemToGive(player)
		if uid == nil or itemId == nil then
			notify(player, "No dusty Common or Uncommon finds to give right now.")
			return
		end
		if not InventoryService.Remove(player, uid) then
			notify(player, "Couldn't give that right now. Please try again.")
			return
		end
		points = Bayanihan.ItemRarities[Items[itemId].rarity] or 0
		thanks = `🎶 The kids will fix up your {Items[itemId].name}. "Salamat po!"`
	else
		thanks = `🎶 "Pasensya na po? Okay lang po! Maligayang Pasko!"`
	end
	visit.answered = true
	Workspace:SetAttribute("CarolersAnswer", choice)
	if points > 0 then
		local counted = BayanihanService.AddPoints(player, points, "carolers")
		thanks ..= if counted > 0 then ` +{counted} Bayanihan` else " (Bayanihan points are full for today)"
		TownNews.Post(`The carolers sang at {player.DisplayName}'s shop and got a pamasko!`, "bayanihan")
	end
	notify(player, thanks :: string)
	log.info(`{player.Name} answered {choice} (+{points} points)`)
	local id = visit.id
	task.delay(Bayanihan.ThanksFor, function()
		if current and current.id == id then
			endVisit("answered")
		end
	end)
end

-- Studio / admin testing: send the carolers to this player's shop now (ignores the hour, the season and once-a-day).
function DoorVisitorService.ForceVisit(player: Player): boolean
	if current then
		endVisit("forced")
	end
	tryStartVisit(player)
	return current ~= nil
end

function DoorVisitorService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	InventoryService = services.InventoryService
	BayanihanService = services.BayanihanService
	PlotService = services.PlotService
	log.info("Init")
end

function DoorVisitorService.Start()
	Remotes.RequestDoorVisitorChoice.OnServerEvent:Connect(function(player, visitId, choice, ...)
		local valid = select("#", ...) == 0 and type(visitId) == "string" and #visitId <= 40 and type(choice) == "string"
			and CHOICES[choice] == true
		if not RemoteGuard.allow(player, "RequestDoorVisitorChoice", 2, valid) then
			return
		end
		local visit = current
		if visit == nil or visit.id ~= visitId or visit.owner ~= player or visit.answered then
			return -- late click, another shop's visit, or already answered: nothing to do
		end
		answer(player, choice)
	end)
	Players.PlayerRemoving:Connect(function(player)
		if current and current.owner == player then
			endVisit("owner left")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Bayanihan.CheckEvery)
			local visit = current
			if visit then
				if os.clock() - visit.started > Bayanihan.StayFor and not visit.answered then
					endVisit("no answer")
				end
			elseif os.clock() >= nextVisitAt then
				tryStartVisit()
			end
		end
	end)
	log.info(`Start: carolers in season {Bayanihan.Season}, game hours {Bayanihan.VisitHours[1]}-{Bayanihan.VisitHours[2]}`)
end

return DoorVisitorService
