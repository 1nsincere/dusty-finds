-- TutorialService.luau (ServerScriptService.Server.Services.TutorialService)
-- Purpose: saves tutorial progress (data.tutorial = { step, done }) when the client reports it with RequestTutorialStep.
-- The client only ASKS; this checks the step against the player's real saved data (Shared.Tutorial), so nobody can
-- mark steps done that they didn't do. Tutorial 2.0 (2026-11-29): a real "done" pays Tutorial.Reward once (tutorial.rewarded).
-- Owner: Dev 3 (Sean). Depends on: DataService (Get, Set), Shared.Tutorial, Shared.Remotes (RequestTutorialStep), Lib.Validate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Tutorial = require(ReplicatedStorage.Shared.Tutorial)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

local TutorialService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("TutorialService", DEBUG)

local DataService, EconomyService, ShipmentService = nil, nil, nil

local function notify(player: any, text: string)
	if typeof(player) == "Instance" then
		Remotes.Notify:FireClient(player, "Info", text)
	end
end

-- The finish reward (Tutorial 2.0, Sean + Ace OK 2026-11-29): paid ONCE (tutorial.rewarded), only after a real "done" (every step
-- checked above), never for a skip. Cash + a free crate; if the delivery spot is full the crate's price comes as cash instead.
function TutorialService.PayReward(player: any): boolean
	if DataService.GetValue(player, "tutorial.rewarded") == true then
		return false
	end
	if not DataService.Set(player, "tutorial.rewarded", true) then -- marked first, so it can never be paid twice
		return false
	end
	local reward = Tutorial.Reward
	local cash = reward.cash
	local crateOk = false
	if ShipmentService and reward.crate then
		crateOk = ShipmentService.GrantCrate(player, reward.crate) == true
		if not crateOk then
			cash += (Crates[reward.crate] and Crates[reward.crate].price or 0) -- full delivery spot: its price instead
		end
	end
	if EconomyService and cash > 0 then
		EconomyService.AddCash(player, cash, "Tutorial")
	end
	local crateName = Crates[reward.crate] and Crates[reward.crate].name or "crate"
	notify(player, if crateOk then `🎁 Tutorial done! +${cash} and a free {crateName} at your door!` else `🎁 Tutorial done! +${cash} (your delivery spot was full, so the {crateName} came as cash)`)
	log.info(player.Name, "tutorial reward:", cash, "cash", crateOk and reward.crate or "no crate")
	return true
end

-- stepId: one of Tutorial.Steps ids (that step is really done), "done" (every step done) or "skip" (player chose to skip).
-- Returns ok, reason.
function TutorialService.ReportStep(player: Player, stepId: string): (boolean, string?)
	local data = DataService.Get(player)
	if data == nil then
		return false, "notLoaded"
	end
	local tutorial = type(data.tutorial) == "table" and data.tutorial or { step = 0, done = false }
	if tutorial.done then
		return false, "alreadyDone"
	end

	if stepId == "skip" or stepId == "done" then
		if stepId == "done" and Tutorial.CurrentStep(data) <= #Tutorial.Steps then
			return false, "notFinished"
		end
		DataService.Set(player, "tutorial.done", true)
		log.info(player.Name, "tutorial", stepId == "skip" and "skipped" or "finished")
		if stepId == "done" then
			TutorialService.PayReward(player)
		end
		return true
	end

	local index = Tutorial.IndexOf(stepId)
	if index == nil then
		return false, "unknownStep"
	end
	if not Tutorial.IsStepDone(stepId, data) then
		return false, "notDone" -- the order rule: a step only counts once the saved data shows it happened
	end
	if index > (tonumber(tutorial.step) or 0) then
		DataService.Set(player, "tutorial.step", index)
		log.info(player.Name, "tutorial step", index, stepId)
	end
	return true
end

function TutorialService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	ShipmentService = services.ShipmentService
	log.info("Init")
end

function TutorialService.Start()
	Remotes.RequestTutorialStep.OnServerEvent:Connect(function(player, stepId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(stepId, 20) and (stepId == "done" or stepId == "skip" or Tutorial.IndexOf(stepId) ~= nil)
		if not RemoteGuard.allow(player, "RequestTutorialStep", 2, valid) then
			return
		end
		TutorialService.ReportStep(player, stepId)
	end)
	log.info("Start")
end

return TutorialService
