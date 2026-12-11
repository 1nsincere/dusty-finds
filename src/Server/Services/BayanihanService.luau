-- BayanihanService.luau (ServerScriptService.Server.Services.BayanihanService)
-- Purpose: the Bayanihan Drive (docs/21 section 3.4). Giving to the carolers earns Bayanihan points: they count for you (saved,
-- per season, with personal milestones) and for the whole server (the gift pile under the park tree grows; when it is full,
-- NOCHE BUENA: everyone online gets a little XP and the park celebrates). A SINK, never a source: rewards are tiny or cosmetic.
-- Other services call AddPoints; there is no remote. Workspace attributes for the clients: BayanihanPoints, BayanihanGoal,
-- NocheBuena (true for a minute).
-- Owner: Dev 1 (Ace), built by Claude 2026-12-08. Depends on: DataService, EconomyService (AddXp), Config.Bayanihan,
-- Workspace.CanalTownWow.BayanPark (GiftPile1..3 with attribute Stage; hidden parts keep ShownTransparency).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local TownNews = require(script.Parent.Parent.Lib.TownNews)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Bayanihan = require(ReplicatedStorage.Shared.Config.Bayanihan)

local BayanihanService = {}
local DEBUG = RunService:IsStudio()
local log = Log.new("BayanihanService", DEBUG)

local DataService, EconomyService
local pool = 0 -- this server's points toward the next Noche Buena
local goal = Bayanihan.GoalPoints
local celebrating = false

local function utcDay(): number
	return math.floor(os.time() / 86400)
end

-- Shows the gift pile stages the pool has reached (stage 1 is always there).
local function refreshPile()
	Workspace:SetAttribute("BayanihanPoints", pool)
	Workspace:SetAttribute("BayanihanGoal", goal)
	local town = Workspace:FindFirstChild("CanalTownWow")
	local park = town and town:FindFirstChild("BayanPark")
	if park == nil then
		return
	end
	local share = if goal > 0 then pool / goal else 0
	for _, pile in park:GetDescendants() do
		local stage = pile:GetAttribute("Stage")
		if type(stage) == "number" and pile.Name:match("^GiftPile") then
			local show = celebrating or share >= (Bayanihan.StageAt[stage] or 0)
			for _, part in pile:GetDescendants() do
				if part:IsA("BasePart") then
					local shown = part:GetAttribute("ShownTransparency")
					if type(shown) == "number" then
						part.Transparency = if show then shown else 1
					end
				end
			end
		end
	end
end

local function nocheBuena()
	celebrating = true
	refreshPile()
	Workspace:SetAttribute("NocheBuena", true)
	Remotes.Announcement:FireAllClients("🎄 NOCHE BUENA! The town's gift pile is full. Salamat sa bayanihan, everyone!", "Bayanihan")
	TownNews.Post("Noche Buena! The gift pile filled up. Salamat sa bayanihan!", "bayanihan")
	for _, player in Players:GetPlayers() do
		if DataService.IsLoaded(player) then
			EconomyService.AddXp(player, Bayanihan.NocheBuenaXp)
			Remotes.Notify:FireClient(player, "Info", `🎁 Noche Buena! +{Bayanihan.NocheBuenaXp} XP for everyone in town.`)
		end
	end
	log.info(`Noche Buena! goal {goal} reached`)
	task.delay(Bayanihan.NocheBuenaSeconds, function()
		celebrating = false
		pool = 0
		goal = math.floor(goal * Bayanihan.GoalGrowth + 0.5)
		Workspace:SetAttribute("NocheBuena", nil)
		refreshPile()
	end)
end

-- Adds points for a good deed. Applies the season reset and the daily cap; returns the points actually counted.
function BayanihanService.AddPoints(player: Player, points: number, reason: string): number
	if not (Validate.isPlayer(player) and Validate.isInteger(points, 1, 100)) or not DataService.IsLoaded(player) then
		return 0
	end
	local data = DataService.GetValue(player, "bayanihan")
	if type(data) ~= "table" then
		return 0
	end
	if data.season ~= Bayanihan.SeasonKey then
		data = { season = Bayanihan.SeasonKey, points = 0, day = 0, today = 0, claimed = {} }
	end
	local today = utcDay()
	if data.day ~= today then
		data.day, data.today = today, 0
	end
	local counted = math.min(points, math.max(0, Bayanihan.DailyPointCap - data.today))
	if counted <= 0 then
		return 0
	end
	local before = data.points
	data.points += counted
	data.today += counted
	local newly = {}
	for _, m in Bayanihan.Milestones do
		if before < m.points and data.points >= m.points and not data.claimed[m.id] then
			data.claimed[m.id] = true
			table.insert(newly, m.label)
		end
	end
	if not DataService.Set(player, "bayanihan", data) then
		return 0
	end
	for _, label in newly do
		-- placeholder rewards (docs/21 decision 4): the Blender cosmetics replace these later
		Remotes.Notify:FireClient(player, "Info", `🏅 Bayanihan milestone: {label}!`)
	end
	log.info(`{player.Name} +{counted} ({reason}), season {data.points}, server pool {pool + counted}/{goal}`)
	if not celebrating then
		pool += counted
		if pool >= goal then
			nocheBuena()
		else
			refreshPile()
		end
	end
	return counted
end

-- Points still allowed today (DoorVisitorService says "the carolers thank you" either way).
function BayanihanService.RoomToday(player: Player): number
	local data = DataService.GetValue(player, "bayanihan")
	if type(data) ~= "table" or data.season ~= Bayanihan.SeasonKey or data.day ~= utcDay() then
		return Bayanihan.DailyPointCap
	end
	return math.max(0, Bayanihan.DailyPointCap - data.today)
end

function BayanihanService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	log.info("Init")
end

function BayanihanService.Start()
	refreshPile()
	log.info(`Start: gift pile goal {goal}, {Bayanihan.DailyPointCap} points a day each`)
end

return BayanihanService
