-- FavorService.luau (ServerScriptService.Server.Services.FavorService)
-- Purpose: neighbour favors (docs/23 step 3). Talk to a neighbour to accept; take a matching restored item to the random
-- house they name and hand it over there for cash + XP. One active favor, a few per day. Talking uses server ProximityPrompts.
-- A favor can also be accepted at a favor board (parts tagged "FavorBoard"): remote RequestAcceptFavor, only near a board.
-- Owner: Dev 1 (Ace). Depends on: Config.Favors, DataService, InventoryService, EconomyService, Shared.FavorRules.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Favors = require(Shared.Config.Favors)
local Items = require(Shared.Config.Items)
local FavorRules = require(Shared.FavorRules)
local Remotes = require(Shared.Remotes)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local StolenItems = require(script.Parent.Parent.Lib.StolenItems)

local DEBUG = RunService:IsStudio()

local FavorService = {}

local DataService, InventoryService, EconomyService = nil, nil, nil
local offered: { [Player]: { uid: string, at: number } } = {} -- the item shown to the player, waiting for the second press
local lastPress: { [Player]: number } = {} -- Talk / Knock cooldown, so a spammed prompt can't flood the server
local PRESS_COOLDOWN = 0.5

local function log(...)
	if DEBUG then
		print("[FavorService]", ...)
	end
end

local function say(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, kind or "Info", text)
end

local function byId(id: string)
	for _, def in Favors.Neighbours do
		if def.id == id then
			return def
		end
	end
	return nil
end

local function today(): number
	return math.floor(os.time() / 86400)
end

-- the saved record with the daily counter reset on a new day
local function record(player: Player): { day: number, done: number, active: string, house: number }?
	local saved = DataService.GetValue(player, "favors")
	if type(saved) ~= "table" then
		return nil
	end
	local copy = table.clone(saved)
	if copy.day ~= today() then
		copy.day, copy.done = today(), 0
	end
	if type(copy.active) == "string" and copy.active ~= "" and byId(copy.active) == nil then
		log(player.Name, "favor for a neighbour no longer in Config/Favors cleared:", copy.active)
		copy.active = "" -- that neighbour was removed from the config: clear it instead of leaving the player stuck
	end
	return copy
end

-- false while this player pressed Talk or Knock less than PRESS_COOLDOWN seconds ago
local function pressAllowed(player: Player): boolean
	local now = os.clock()
	if now - (lastPress[player] or -math.huge) < PRESS_COOLDOWN then
		return false
	end
	lastPress[player] = now
	return true
end

-- the same player, neighbour, day and number done always roll the same house, so dropping and retaking is no free re-roll
local function seedFor(player: Player, def, day: number, done: number): number
	local hash = 5381
	for _, byte in { string.byte(`{player.UserId}:{day}:{def.id}:{done}`, 1, -1) } do
		hash = (hash * 33 + byte) % 2147483647
	end
	return hash
end

local function vector(list): Vector3
	return Vector3.new(list[1], list[2], list[3])
end

-- a random delivery address that is not right next to the neighbour who asks
local function distance(def, house: number): number
	return (vector(Favors.Houses[house]) - vector(def.spot)).Magnitude
end

-- the first delivery of the day is always a short one (or the closest address, if every house is far from this neighbour)
local function pickHouse(player: Player, def, day: number, done: number): number?
	local choices, nearest, nearestFar = {}, nil, math.huge
	for index, spot in Favors.Houses do
		local far = (vector(spot) - vector(def.spot)).Magnitude
		if far > 60 then
			if done > 0 or far < Favors.FarStuds then
				table.insert(choices, index)
			end
			if far < nearestFar then
				nearest, nearestFar = index, far
			end
		end
	end
	if #choices == 0 then
		return nearest -- Ma'am Cora: every address is over FarStuds from her, and NextInteger(1, 0) would error
	end
	return choices[Random.new(seedFor(player, def, day, done)):NextInteger(1, #choices)]
end

local function publish(player: Player)
	local rec = record(player)
	local def = rec and byId(rec.active)
	if rec and def and not Favors.Houses[rec.house] then
		-- a save with no (or an old) house, e.g. left by the Ma'am Cora crash: give it one; if none fits, drop the favor
		local house = pickHouse(player, def, rec.day, rec.done)
		log(player.Name, "repaired the favor house for", def.id, "->", house)
		if house then
			rec.house = house
		else
			rec.active, def = "", nil
		end
		DataService.Set(player, "favors", rec)
	end
	player:SetAttribute("DF_FavorFar", if rec and def and distance(def, rec.house) >= Favors.FarStuds then true else nil)
	player:SetAttribute("DF_FavorHouse", if rec and def then rec.house else nil)
	player:SetAttribute("DF_Favor", if def then `Deliver {def.want} to the 📦 house, for {def.name}` else nil)
	-- read-only count for the favor boards (docs/33 Q2); the server still checks PerDay itself on every Talk
	player:SetAttribute("DF_FavorsLeft", if rec then math.max(0, Favors.PerDay - rec.done) else nil)
end

-- the CHEAPEST matching item, so a favor never takes a treasure by accident
local function pick(player: Player, def): (string?, any, number)
	return FavorRules.cheapest(def, DataService.GetValue(player, "inventory"), function(uid)
		return StolenItems.Is(player, uid) -- a robber has it: it can't be sold, so not given either
	end)
end

function FavorService.Talk(player: Player, id: string)
	local def = byId(id)
	local rec = record(player)
	if not def or not rec then
		return
	end
	if rec.active == "" then
		local tutorial = DataService.GetValue(player, "tutorial")
		if not (tutorial and tutorial.done) then
			say(player, `{def.name}: "Finish learning your shop first, ha."`)
		elseif rec.done >= Favors.PerDay then
			say(player, `{def.name}: "You've helped enough today. Balik ka bukas!"`)
		elseif pick(player, def) == nil then
			say(player, `You need {def.want} first. Restore one and keep it in your inventory.`)
		else
			local house = pickHouse(player, def, rec.day, rec.done)
			if not house then
				warn("[FavorService] no delivery address over 60 studs from", def.id)
				return
			end
			rec.active = def.id
			rec.house = house
			DataService.Set(player, "favors", rec)
			publish(player)
			say(player, `{def.name}: "{def.ask}" Deliver {def.want} to the house marked 📦.`)
			log(player.Name, "accepted", def.id)
		end
		return
	end
	local other = byId(rec.active)
	say(player, if rec.active == def.id
		then `{def.name}: "Hatid mo sa bahay na may 📦, ha."`
		else `{def.name}: "Busy ka pa kay {if other then other.name else "someone"}. Mamaya na lang."`)
end

local function nearBoard(player: Player): boolean
	local character = player.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	if not body then
		return false
	end
	for _, board in CollectionService:GetTagged("FavorBoard") do
		if board:IsA("BasePart") and board:IsDescendantOf(Workspace) and (board.Position - body.Position).Magnitude <= Favors.BoardReach then
			return true
		end
	end
	return false
end

-- Accept from a favor board: the same rules as talking to the neighbour (tutorial, PerDay, one at a time, has the item), checked in Talk.
function FavorService.AcceptAtBoard(player: Player, id: string)
	if nearBoard(player) then
		FavorService.Talk(player, id)
	else
		say(player, "Go back to a favor board to take a request.")
	end
end

function FavorService.Deliver(player: Player, house: number)
	local rec = record(player)
	local def = rec and byId(rec.active)
	if not rec or not def or rec.house ~= house then
		return
	end
	local uid, item, price = pick(player, def)
	if not uid then
		say(player, `Nothing to deliver yet: restore {def.want} and keep it in your inventory.`)
		return
	end
	local rate = if distance(def, house) >= Favors.FarStuds then Favors.FarPayMultiplier else Favors.PayMultiplier
	local pay = math.floor(price * rate + 0.5)
	local shown = offered[player]
	if not (shown and shown.uid == uid and os.clock() - shown.at < 10) then
		offered[player] = { uid = uid, at = os.clock() }
		say(player, `Give your {Items[item.itemId].name or item.itemId} ({item.stars}★) for ${pay}? Knock again to hand it over.`)
		return
	end
	offered[player] = nil
	if not InventoryService.Remove(player, uid) then
		return
	end
	rec.active = ""
	rec.done += 1
	DataService.Set(player, "favors", rec)
	EconomyService.AddCash(player, pay, "favor")
	EconomyService.AddXp(player, Favors.Xp)
	publish(player)
	say(player, `Delivered! {def.name}: "{def.thanks}" +${pay}`)
	log(player.Name, "delivered to", def.id, pay)
end

function FavorService.Drop(player: Player): boolean
	local rec = record(player)
	if not rec or rec.active == "" then
		return false
	end
	rec.active = ""
	DataService.Set(player, "favors", rec)
	offered[player] = nil
	publish(player)
	say(player, "Favor dropped. You can take another one.")
	return true
end

local function spawnNeighbour(def, folder: Folder)
	local template = ServerStorage:FindFirstChild("NPCs") and ServerStorage.NPCs:FindFirstChild(def.model)
	if not template then
		warn("[FavorService] no NPC model", def.model)
		return
	end
	local model = template:Clone()
	model.Name = def.id
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = def.name
	end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not root then
		warn("[FavorService] NPC model has no HumanoidRootPart or PrimaryPart", def.model)
		return
	end
	local box, size = model:GetBoundingBox()
	local feet = box.Position.Y - size.Y / 2
	local at = Vector3.new(def.spot[1], def.spot[2] + (root.Position.Y - feet), def.spot[3])
	model:PivotTo(CFrame.lookAt(at, at + Vector3.new(def.face[1], def.face[2], def.face[3])))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- so the marker is visible from afar

	local gui = Instance.new("BillboardGui")
	gui.Name = "FavorMarker"
	gui.Size = UDim2.fromOffset(130, 36)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 220
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "❗ " .. def.name
	text.Font = Enum.Font.GothamBold
	text.TextSize = 16
	text.TextColor3 = Color3.fromRGB(255, 226, 120)
	text.TextStrokeTransparency = 0.2
	text.Parent = gui
	gui.Parent = root

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = def.name
	prompt.ActionText = "Talk"
	prompt.MaxActivationDistance = Favors.Reach - 3
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local body = character and character:FindFirstChild("HumanoidRootPart")
		if body and (body.Position - root.Position).Magnitude <= Favors.Reach and pressAllowed(player) then
			FavorService.Talk(player, def.id)
		end
	end)
	model.Parent = folder
end

-- an invisible door marker with a prompt at every delivery address (the client only enables the player's own one)
local function buildHouses()
	local model = Instance.new("Model")
	model.Name = "FavorHouses"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for index, spot in Favors.Houses do
		local part = Instance.new("Part")
		part.Name = "House" .. index
		part.Size = Vector3.new(1, 1, 1)
		part.Position = vector(spot) + Vector3.new(0, 3, 0)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = "Delivery"
		prompt.ActionText = "Knock"
		prompt.MaxActivationDistance = Favors.Reach - 3
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local body = character and character:FindFirstChild("HumanoidRootPart")
			if body and (body.Position - part.Position).Magnitude <= Favors.Reach and pressAllowed(player) then
				FavorService.Deliver(player, index)
			end
		end)
		part.Parent = model
	end
	model.Parent = Workspace
end

function FavorService.Init(services)
	DataService = services.DataService
	InventoryService = services.InventoryService
	EconomyService = services.EconomyService
end

function FavorService.Start()
	if not Favors.Enabled then
		return
	end
	-- player hooks first, so a problem while building the NPCs or houses below can't stop them (no chip, no drop)
	Remotes.RequestDropFavor.OnServerEvent:Connect(function(player, ...)
		if RemoteGuard.allow(player, "RequestDropFavor", 1, select("#", ...) == 0) then
			FavorService.Drop(player)
		end
	end)
	Remotes.RequestAcceptFavor.OnServerEvent:Connect(function(player, id, ...)
		local valid = select("#", ...) == 0 and type(id) == "string" and byId(id) ~= nil
		if RemoteGuard.allow(player, "RequestAcceptFavor", 2, valid) then
			FavorService.AcceptAtBoard(player, id)
		end
	end)
	DataService.OnPlayerLoaded(publish) -- on join, and at once for players already loaded
	if Favors.ShowNeighbours then
		local folder = Instance.new("Folder")
		folder.Name = "FavorNeighbours"
		folder.Parent = Workspace
		for _, def in Favors.Neighbours do
			spawnNeighbour(def, folder)
		end
	end
	buildHouses()
	Players.PlayerRemoving:Connect(function(player)
		offered[player] = nil
		lastPress[player] = nil
	end)
end

return FavorService
