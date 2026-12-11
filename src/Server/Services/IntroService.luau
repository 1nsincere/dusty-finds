-- IntroService.luau (ServerScriptService.Server.Services.IntroService)
-- Purpose: the server side of the new-player intro "The Last Lantern" (docs/24). Owns data.intro, hands over the LastLantern
-- once, and checks every RequestIntroBeat: a beat counts only if it is the saved beat + 1 AND its real condition holds
-- (beat 3: the lantern is restored; beat 4: the player stands by the Heart of the Town). The client only ASKS.
-- Also hangs the lit lantern above each keeper's shop counter (KeeperLantern, everyone sees it; swept every few seconds).
-- Owner: Dev 1 (Ace). Depends on: DataService, InventoryService, PlotService (GetPlot), Shared.Config.Intro,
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

local DataService, InventoryService, PlotService = nil, nil, nil
local HANG_NAME = "KeeperLantern" -- the lit lantern above a keeper's counter (docs/24 step 7), one per plot
local HANG_HEIGHT = 3.4 -- studs above the counter top
local SWEEP_SECONDS = 4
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

-- Marks the intro done (never shows again). A skip or timeout still leaves the player with a restored lantern.
function IntroService.Finish(player: Player, why: string): boolean
	if DataService.GetValue(player, "intro.done") == true then
		return false
	end
	local uid, item = findLantern(player)
	if uid == nil and DataService.GetValue(player, "intro.lanternGiven") ~= true then
		IntroService.GiveLantern(player, true)
	elseif uid and item and not RESTORED_STATES[item.state] then
		InventoryService.Update(player, uid, { state = "Restored", stars = Intro.SkipStars })
	end
	DataService.Set(player, "intro.beat", Intro.LAST_BEAT)
	DataService.Set(player, "intro.done", true)
	log.info(player.Name, "intro finished:", why)
	return true
end

-- ===== the lantern above the counter (everyone sees it; it follows the keeper to whatever plot they get) =====

local function counterTop(plot: Instance): Vector3?
	local props = plot:FindFirstChild("ShopProps")
	local counter = (props and props:FindFirstChild("CashCounter")) or plot:FindFirstChild("Counter")
	if counter and counter:IsA("Model") then
		local cf, size = counter:GetBoundingBox()
		return cf.Position + Vector3.new(0, size.Y / 2, 0)
	elseif counter and counter:IsA("BasePart") then
		return counter.Position + Vector3.new(0, counter.Size.Y / 2, 0)
	end
	return nil
end

local function hangLantern(player: Player)
	local plot = PlotService and PlotService.GetPlot(player)
	if plot == nil or plot:FindFirstChild(HANG_NAME) or DataService.GetValue(player, "intro.done") ~= true then
		return
	end
	local uid, item = findLantern(player)
	if uid == nil or not RESTORED_STATES[item.state] or item.state == "Displayed" then
		return
	end
	local top = counterTop(plot)
	if top == nil then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = HANG_NAME
	holder:SetAttribute("OwnerUserId", player.UserId)
	local lantern = LanternProp.Build(Intro.ItemId)
	lantern.Parent = holder
	LanternProp.PlaceAt(lantern, CFrame.new(top + Vector3.new(0, HANG_HEIGHT, 0)))
	local _, size = lantern:GetBoundingBox()
	local chain = Instance.new("Part")
	chain.Name = "Chain"
	chain.Size = Vector3.new(0.12, 3, 0.12)
	chain.Color = Color3.fromRGB(43, 43, 46)
	chain.Material = Enum.Material.Metal
	chain.Anchored, chain.CanCollide, chain.CanQuery, chain.CanTouch = true, false, false, false
	chain.Position = top + Vector3.new(0, HANG_HEIGHT + size.Y + 1.5, 0)
	chain.Parent = holder
	holder.Parent = plot
	log.info(player.Name, "lantern hung above the counter in", plot.Name)
end

-- Removes lanterns whose keeper left the plot, and hangs one for every keeper who has none yet.
local function sweepLanterns()
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		local hung = plot:FindFirstChild(HANG_NAME)
		if hung and hung:GetAttribute("OwnerUserId") ~= plot:GetAttribute("OwnerUserId") then
			hung:Destroy()
		end
	end
	for _, player in Players:GetPlayers() do
		if DataService.Get(player) then
			pcall(hangLantern, player)
		end
	end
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
	PlotService = services.PlotService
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
	task.spawn(function()
		while true do
			task.wait(SWEEP_SECONDS)
			sweepLanterns()
		end
	end)
	log.info("Start")
end

return IntroService
