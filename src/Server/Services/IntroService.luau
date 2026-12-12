-- IntroService.luau (ServerScriptService.Server.Services.IntroService)
-- Purpose: the server side of the new-player intro "The Last Lantern" (docs/24). Owns data.intro, hands over the LastLantern
-- once, and checks every RequestIntroBeat: a beat counts only if it is the saved beat + 1 AND its real condition holds
-- (beat 3: the lantern is restored; beat 4: the player stands by the Heart of the Town). The client only ASKS.
-- Movie cut (2026-12-12): when the intro ends the lantern leaves the bag (it stays as Collection #001) and lives on the
-- plaza pedestal: ONE lit lantern there for everyone (PlazaLantern). A player still in the intro hides it on their screen.
-- Owner: Dev 1 (Ace). Depends on: DataService, InventoryService, CollectionBookService, Shared.Config.Intro,
-- Shared.LanternProp, Shared.Remotes (RequestIntroBeat), Lib.Validate, Lib.RemoteGuard, Lib.Log.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Intro = require(ReplicatedStorage.Shared.Config.Intro)
local LanternProp = require(ReplicatedStorage.Shared.LanternProp)

local IntroService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("IntroService", DEBUG)

local DataService, InventoryService, CollectionBookService = nil, nil, nil
local timers: { [Player]: boolean } = {} -- the safety timeout is running for this player (this session)

local RESTORED_STATES = { Restored = true, Displayed = true, Exhibited = true }

-- The player's LastLantern (uid, item), if they have one.
local function findLantern(player: Player): (string?, any)
	local data = DataService.Get(player)
	if data == nil or type(data.inventory) ~= "table" then
		return nil, nil
	end
	for uid, item in data.inventory do
		if type(item) == "table" and item.itemId == Intro.ItemId then
			return uid, item
		end
	end
	return nil, nil
end

local function pedestal(): BasePart?
	local node: Instance? = workspace
	for _, name in Intro.PedestalPath do
		node = node and node:FindFirstChild(name)
	end
	if node and node:IsA("Model") then
		return node.PrimaryPart or node:FindFirstChildWhichIsA("BasePart", true)
	end
	return if node and node:IsA("BasePart") then node else nil
end

-- Hands over the lantern, dirty, at most once per account (intro.lanternGiven is marked first).
-- restored = true (skip / timeout): it arrives already restored. Returns ok, reason.
function IntroService.GiveLantern(player: Player, restored: boolean?): (boolean, string?)
	if DataService.GetValue(player, "intro.lanternGiven") == true then
		return false, "alreadyGiven"
	end
	if findLantern(player) ~= nil then -- one already in the bag (e.g. a test reset): never a second
		DataService.Set(player, "intro.lanternGiven", true)
		return true, nil
	end
	if not DataService.Set(player, "intro.lanternGiven", true) then
		return false, "saveFailed"
	end
	local uid, reason = InventoryService.Add(player, Intro.ItemId, { state = "Dirty" })
	if uid == nil then
		warn("[IntroService] could not give the lantern to", player.Name, reason)
		DataService.Set(player, "intro.lanternGiven", false) -- nothing was given, so a later try may give it
		return false, reason
	end
	if restored then
		InventoryService.Update(player, uid, { state = "Restored", stars = Intro.SkipStars })
	end
	log.info(player.Name, "got the lantern", restored and "(restored)" or "(dirty)")
	return true, nil
end

-- Marks the intro done (never shows again). A skip or timeout still counts: the lantern is Collection #001 either way.
function IntroService.Finish(player: Player, why: string): boolean
	if DataService.GetValue(player, "intro.done") == true then
		return false
	end
	local uid, item = findLantern(player)
	local stars = Intro.SkipStars
	if uid and item and RESTORED_STATES[item.state] and type(item.stars) == "number" then
		stars = item.stars
	end
	DataService.Set(player, "intro.beat", Intro.LAST_BEAT)
	DataService.Set(player, "intro.done", true)
	-- the lantern goes to the plaza (docs/24 movie cut): out of the bag, kept as Collection #001 with its stars
	if CollectionBookService then
		CollectionBookService.RecordRestored(player, Intro.ItemId, math.clamp(math.floor(stars), 1, 3), false)
	end
	if uid then
		InventoryService.Remove(player, uid)
	end
	DataService.Set(player, "intro.lanternGiven", true)
	log.info(player.Name, "intro finished:", why)
	return true
end

-- ===== the lantern on the plaza pedestal: one, lit, for everyone (a new player's client hides it while their town is dark) =====

local function placePlazaLantern(): boolean
	local node: Instance? = workspace
	for _, name in Intro.PedestalPath do
		node = node and node:FindFirstChild(name)
	end
	if node == nil or node:FindFirstChild(Intro.PlazaLanternName) then
		return node ~= nil
	end
	local top = node:FindFirstChild("Top")
	local socket = top and top:FindFirstChild("LanternSocket")
	if not (socket and socket:IsA("Attachment")) then
		return false
	end
	local lantern = LanternProp.Build(Intro.ItemId)
	lantern.Name = Intro.PlazaLanternName
	LanternProp.PlaceAt(lantern, socket.WorldCFrame)
	lantern.Parent = node
	log.info("the Last Lantern burns on the Puso ng Bayan")
	return true
end

local function startTimeout(player: Player)
	if timers[player] then
		return
	end
	timers[player] = true
	task.delay(Intro.TimeoutSeconds, function()
		timers[player] = nil
		if player.Parent == Players and DataService.Get(player) and DataService.GetValue(player, "intro.done") ~= true then
			IntroService.Finish(player, "timeout")
		end
	end)
end

-- beat: one of Intro.Beat (0 = skip). Returns ok, reason.
-- Reasons: notLoaded, alreadyDone, outOfOrder, noLantern, notRestored, noPedestal, tooFar, plus GiveLantern's.
function IntroService.ReportBeat(player: Player, beat: number): (boolean, string?)
	local data = DataService.Get(player)
	if data == nil then
		return false, "notLoaded"
	end
	local intro = type(data.intro) == "table" and data.intro or { done = false, beat = 0 }
	if intro.done == true then
		return false, "alreadyDone"
	end
	if beat == Intro.Beat.Skip then
		IntroService.Finish(player, "skip")
		return true, nil
	end
	local saved = tonumber(intro.beat) or 0
	-- Rejoining mid-way restarts at the pier (docs/24 section 3), so the client may send the Pier beat again: harmless.
	if not (beat == saved + 1 or (beat == Intro.Beat.Pier and saved >= Intro.Beat.Pier)) then
		return false, "outOfOrder"
	end

	if beat == Intro.Beat.Pier then
		if intro.lanternGiven ~= true then
			local ok, reason = IntroService.GiveLantern(player, false)
			if not ok then
				return false, reason
			end
		end
	elseif beat == Intro.Beat.Restored then
		local uid, item = findLantern(player)
		if uid == nil then
			return false, "noLantern"
		end
		if not RESTORED_STATES[item.state] then
			return false, "notRestored"
		end
	elseif beat == Intro.Beat.Placed then
		local part = pedestal()
		if part == nil then
			warn("[IntroService] no pedestal at workspace." .. table.concat(Intro.PedestalPath, "."))
			return false, "noPedestal"
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) or (root.Position - part.Position).Magnitude > Intro.PedestalRange then
			return false, "tooFar"
		end
	elseif beat == Intro.Beat.Done then
		IntroService.Finish(player, "done")
		return true, nil
	end

	if beat > saved then
		DataService.Set(player, "intro.beat", beat)
	end
	startTimeout(player)
	log.info(player.Name, "intro beat", beat)
	return true, nil
end

function IntroService.Init(services)
	DataService = services.DataService
	InventoryService = services.InventoryService
	CollectionBookService = services.CollectionBookService -- nil in tests that only pass what they need
	log.info("Init")
end

function IntroService.Start()
	Remotes.RequestIntroBeat.OnServerEvent:Connect(function(player, beat, ...)
		local valid = select("#", ...) == 0 and Validate.isInteger(beat, 0, Intro.LAST_BEAT)
		if not RemoteGuard.allow(player, "RequestIntroBeat", 2, valid) then
			return
		end
		local ok, reason = IntroService.ReportBeat(player, beat)
		if not ok then
			log.info(player.Name, "beat", beat, "refused:", reason)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		timers[player] = nil
	end)
	task.spawn(function() -- workspace.Intro is a Studio object: wait for it, never forever
		for _ = 1, 30 do
			if placePlazaLantern() then
				return
			end
			task.wait(2)
		end
		warn("[IntroService] no Puso ng Bayan pedestal: the plaza lantern was not placed")
	end)
	log.info("Start")
end

return IntroService
