-- CriticService.luau (ServerScriptService.Server.Services.CriticService)
-- Purpose: Don Kritiko's visit (Sean, Ace OK 2026-11-29; Config/Critic, Config/Mutations). EventService runs the event
-- (CriticVisit: 5-min warning, Critic Day every Critic.EveryNthDay days) and calls StartTour when it goes Active. Don Kritiko then
-- visits every shop in turn: he appears at its front in a puff of gold, walks in, studies the best pedestal items (remarks over
-- his head), writes his verdict, scores the shop out of 100 (Score: exhibit, full, tidy, style, owner present, greeted), gives
-- 1-5 stars, rolls MUTATIONS on that shop's pedestal items (RollMutations: always good, only upgrades), tells the owner
-- (CriticVerdict card) and everyone (toast), and walks out. His score goes to EventService.RecordCritic (Top 3 card). When the
-- event ends, TourEnded makes the best shop "Critic's Choice" (a gold sign floating above the shop front) until his next visit.
-- He glows gold through walls with a ▼ marker for everyone. The shop owner can "Greet Don Kritiko" (a ProximityPrompt; server
-- checks who and how far) for bonus points. Everything is decided here on the server; mutations are saved on the item.
-- Owner: Dev 3 (Sean). Depends on: DataService, InventoryService (Update, CountWaitingBoxes), DisplayService (SyncSlots),
-- EventService (RecordCritic), PlotService (GetPlot), HoursService (IsInsideShop), CustomerNpcService (_walkTo, _startAnimations),
-- Shared.Config (Critic, Mutations, Items, Rarities, Events), Remotes (CriticVerdict, Notify, Announcement), Lib.Validate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local TownNews = require(script.Parent.Parent.Lib.TownNews)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Critic = require(ReplicatedStorage.Shared.Config.Critic)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Events = require(ReplicatedStorage.Shared.Config.Events)

local CriticService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("CriticService", DEBUG)

local DataService, InventoryService, DisplayService, EventService, PlotService, HoursService, CustomerNpcService =
	nil, nil, nil, nil, nil, nil, nil

local LIFT = Vector3.new(0, 3, 0) -- markers sit on the floor; a rig stands above them
local GOLD = Color3.fromRGB(255, 205, 90)
local BURGUNDY = Color3.fromRGB(107, 30, 42)

local tour = { runId = -1, done = true }
local judging: { owner: Player?, greeted: boolean } = { owner = nil, greeted = false }
local body: Model? = nil
local bubble: TextLabel? = nil
local choicePlot: Instance? = nil

-- ===== Pure rules (Tests/CriticCheck) =====

-- 0..1: how impressive one pedestal item is for a player of this level (rarity against what is "great" at that level,
-- plus a little for stars and Golden).
function CriticService.ItemPoints(rarityIndex: number, stars: number?, golden: boolean?, level: number?): number
	local great = math.clamp(Critic.GreatRarityBase + (level or 1) * Critic.GreatRarityPerLevel, 3, 8)
	local base = math.min(1, (rarityIndex or 1) / great)
	local bonus = 0.1 * (math.clamp(stars or 1, 1, 3) - 1) + (if golden then 0.2 else 0)
	return math.clamp(base * 0.8 + bonus, 0, 1)
end

-- The verdict out of 100 and its parts (each 0..1). input: { level, exhibits = { { rarity, stars, golden } }, exhibitSlots,
-- displayFilled, displaySlots, waitingBoxes, painted, skinned, present, greeted }.
function CriticService.Score(input): (number, { [string]: number })
	local points = {}
	for _, e in input.exhibits or {} do
		table.insert(points, CriticService.ItemPoints(e.rarity, e.stars, e.golden, input.level))
	end
	table.sort(points, function(a, b)
		return a > b
	end)
	local best = 0
	for i = 1, Critic.MaxPedestals do
		best += points[i] or 0
	end
	local filledExhibits = #(input.exhibits or {})
	local slots = (input.displaySlots or 0) + (input.exhibitSlots or 0)
	local parts = {
		exhibit = best / Critic.MaxPedestals,
		full = if slots > 0 then math.clamp(((input.displayFilled or 0) + filledExhibits) / slots, 0, 1) else 0,
		tidy = math.clamp(1 - (input.waitingBoxes or 0) / Critic.BoxesForZeroTidy, 0, 1),
		style = (if input.painted then 0.5 else 0) + (if input.skinned then 0.5 else 0),
		present = if input.present then 1 else 0,
		greet = if input.greeted then 1 else 0,
	}
	local score = 0
	for part, weight in Critic.Weights do
		score += (parts[part] or 0) * weight
	end
	return math.clamp(math.floor(score + 0.5), 0, 100), parts
end

function CriticService.StarsFor(score: number): number
	local stars = 1
	for _, threshold in Critic.Stars do
		if score >= threshold then
			stars += 1
		end
	end
	return math.min(stars, 5)
end

-- Which pedestal items mutate: { { uid, mutation } }. items = { { uid, mutation? } }. Only an UPGRADE counts (a better tier).
function CriticService.RollMutations(stars: number, items: { { [string]: any } }, rng: Random): { { uid: string, mutation: string } }
	local roll = Mutations.ROLLS[math.clamp(stars, 1, 5)]
	local out = {}
	if roll == nil or #items == 0 then
		return out
	end
	local list = table.clone(items)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	local total = 0
	for _, w in roll.weights do
		total += w
	end
	for i = 1, math.min(roll.items, #list) do
		if rng:NextNumber() < roll.chance and total > 0 then
			local pick = rng:NextNumber() * total
			local chosen = nil
			for _, def in Mutations.LIST do -- fixed order: the same seed gives the same pick
				local w = roll.weights[def.id] or 0
				if w > 0 then
					pick -= w
					if pick <= 0 then
						chosen = def
						break
					end
				end
			end
			local current = Mutations.BY_ID[list[i].mutation or ""]
			if chosen and (current == nil or chosen.tier > current.tier) then
				table.insert(out, { uid = list[i].uid, mutation = chosen.id })
			end
		end
	end
	return out
end

-- ===== Helpers =====

local function notify(player: Player, kind: string, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind, text)
	end
end

local function notifyOthers(except: Player?, text: string)
	for _, player in Players:GetPlayers() do
		if player ~= except then
			Remotes.Announcement:FireClient(player, text, "Critic") -- a Don Kritiko plate (docs/19)
		end
	end
end

local function say(text: string)
	if bubble then
		bubble.Text = text
		bubble.Parent.Enabled = text ~= ""
	end
end

local function pathPoint(plot: Instance, name: string): Vector3?
	local path = plot:FindFirstChild("CustomerPath")
	local part = path and path:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part.Position else nil
end

local function itemName(itemId: string): string
	local def = Items[itemId]
	return if def then def.name else itemId
end

local function rarityIndex(itemId: string): number
	local def = Items[itemId]
	local rarity = def and Rarities[def.rarity]
	return if rarity then rarity.index else 1
end

-- ===== His body (the stand-in until ServerStorage.NPCs.DonKritiko exists) =====

local function weld(part: BasePart, to: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = to.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
end

local function addTopHat(model: Model)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	for _, acc in model:GetChildren() do -- the template's own hat / hair would poke through
		if acc:IsA("Accessory") then
			acc:Destroy()
		end
	end
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		weld(p, head, offset)
		p.Parent = model
		return p
	end
	local up = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis is X: stand it up
	local top = head.Size.Y / 2
	piece("HatBrim", Vector3.new(0.15, 2.0, 2.0), CFrame.new(0, top + 0.05, 0) * up, BURGUNDY)
	piece("HatCrown", Vector3.new(1.3, 1.25, 1.25), CFrame.new(0, top + 0.75, 0) * up, BURGUNDY)
	piece("HatBand", Vector3.new(0.25, 1.3, 1.3), CFrame.new(0, top + 0.28, 0) * up, GOLD, Enum.Material.Metal)
	local hand = model:FindFirstChild("LeftHand") or model:FindFirstChild("Left Arm")
	if hand and hand:IsA("BasePart") then
		local pad = Instance.new("Part")
		pad.Name = "Notepad"
		pad.Size = Vector3.new(0.9, 0.12, 1.1)
		pad.Color = Color3.fromRGB(74, 46, 34)
		pad.Material = Enum.Material.Leather
		weld(pad, hand, CFrame.new(0, -0.35, -0.35))
		pad.Parent = model
	end
end

local function buildBody(at: Vector3): Model?
	local templates = ServerStorage:FindFirstChild("NPCs")
	local own = templates and templates:FindFirstChild(Critic.OwnModel)
	local template = own or (templates and (templates:FindFirstChild(Critic.NpcTemplate) or templates:FindFirstChildWhichIsA("Model")))
	if not (template and template:IsA("Model")) then
		return nil
	end
	local model = template:Clone()
	model.Name = "DonKritiko"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or model.PrimaryPart == nil then
		model:Destroy()
		return nil
	end
	humanoid.DisplayName = "🎩 " .. Critic.Name
	humanoid.WalkSpeed = 12 -- a dignified stroll
	if own == nil then
		addTopHat(model)
	end
	local glow = Instance.new("Highlight") -- gold, seen through walls by everyone: there is no missing him
	glow.FillColor = GOLD
	glow.FillTransparency = 0.8
	glow.OutlineColor = GOLD
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Parent = model
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	-- a gold ▼ over him, far and through walls
	local marker = Instance.new("BillboardGui")
	marker.Name = "CriticMarker"
	marker.Size = UDim2.fromOffset(46, 46)
	marker.StudsOffset = Vector3.new(0, 5.2, 0)
	marker.AlwaysOnTop = true
	marker.MaxDistance = 1500
	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▼"
	arrow.TextScaled = true
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextColor3 = GOLD
	arrow.TextStrokeTransparency = 0
	arrow.TextStrokeColor3 = Color3.fromRGB(80, 50, 10)
	arrow.Parent = marker
	marker.Parent = head
	-- his remarks
	local talk = Instance.new("BillboardGui")
	talk.Name = "CriticBubble"
	talk.Size = UDim2.fromOffset(240, 40)
	talk.StudsOffset = Vector3.new(0, 3.6, 0)
	talk.MaxDistance = 90
	talk.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 248, 232)
	label.BackgroundTransparency = 0.05
	label.TextColor3 = Color3.fromRGB(70, 40, 20)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = label
	label.Parent = talk
	talk.Parent = head
	bubble = label
	-- the owner greets him (server checks who is being judged and how far)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GreetPrompt"
	prompt.ActionText = "Greet " .. Critic.Name
	prompt.ObjectText = "🎩 The Critic"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Critic.GreetRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart
	prompt.Triggered:Connect(function(player)
		local root = model.PrimaryPart
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if player ~= judging.owner or judging.greeted or not (root and hrp) then
			if player ~= judging.owner then
				notify(player, "Problem", `🎩 {Critic.Name} only greets the owner of the shop he is judging.`)
			end
			return
		end
		if (hrp.Position - root.Position).Magnitude > Critic.GreetRange + 6 then
			return
		end
		judging.greeted = true
		say((string.gsub(Critic.Thanks, "{name}", player.DisplayName)))
		notify(player, "Good", `🎩 {Critic.Name} tips his hat to you! (+{Critic.Weights.greet} pts)`)
	end)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false -- he never blocks a doorway or a customer
		end
	end
	model:PivotTo(CFrame.new(at + LIFT))
	local folder = Workspace:FindFirstChild("EventProps") or Instance.new("Folder")
	folder.Name = "EventProps"
	folder.Parent = Workspace
	model.Parent = folder
	model.PrimaryPart:SetNetworkOwner(nil)
	if CustomerNpcService and CustomerNpcService._startAnimations then
		CustomerNpcService._startAnimations(model, humanoid)
	end
	return model
end

local function removeBody()
	if body then
		body:Destroy()
		body = nil
		bubble = nil
	end
end

-- Appear at `at` (a puff of gold), or move there if he is already out.
local function appearAt(at: Vector3, lookAt: Vector3?)
	if body == nil then
		body = buildBody(at)
	end
	if body == nil then
		return
	end
	local cf = if lookAt then CFrame.lookAt(at + LIFT, Vector3.new(lookAt.X, at.Y + LIFT.Y, lookAt.Z)) else CFrame.new(at + LIFT)
	body:PivotTo(cf)
	local root = body.PrimaryPart
	if root then
		local puff = Instance.new("ParticleEmitter")
		puff.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		puff.Color = ColorSequence.new(Color3.new(1, 1, 1), GOLD)
		puff.LightEmission = 1
		puff.Rate = 0
		puff.Lifetime = NumberRange.new(0.8, 1.4)
		puff.Speed = NumberRange.new(6, 12)
		puff.SpreadAngle = Vector2.new(180, 180)
		puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		puff.Parent = root
		puff:Emit(60)
		task.delay(1.6, function()
			puff:Destroy()
		end)
	end
	task.wait(Critic.ArriveFade)
end

local function walkTo(owner: Player, target: Vector3): boolean
	if body == nil then
		return false
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local npc = { id = "critic", player = owner, model = body, humanoid = humanoid, gone = false }
	local ok, reached = pcall(CustomerNpcService._walkTo, npc, target, true)
	return ok and reached == true
end

local function face(target: Vector3)
	if body and body.PrimaryPart then
		local root = body.PrimaryPart
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(target.X, root.Position.Y, target.Z))
	end
end

-- ===== One shop =====

-- The owner's pedestal items (Exhibited, on an enabled slot) with the slot part they stand on.
local function exhibitsOf(owner: Player, plot: Instance)
	local out = {}
	local slots = plot:FindFirstChild("ExhibitSlots")
	for uid, item in DataService.GetValue(owner, "inventory") or {} do
		if item.state == "Exhibited" and type(item.slot) == "number" then
			local part = slots and slots:FindFirstChild("Exhibit" .. item.slot)
			if part and part:IsA("BasePart") and part:GetAttribute("Enabled") ~= false then
				table.insert(out, {
					uid = uid, itemId = item.itemId, rarity = rarityIndex(item.itemId), stars = item.stars, golden = item.golden,
					mutation = item.mutation, part = part,
				})
			end
		end
	end
	return out
end

local function countSlots(folder: Instance?): (number, number)
	local enabled, filled = 0, 0
	for _, slot in (if folder then folder:GetChildren() else {}) do
		if slot:IsA("BasePart") and slot:GetAttribute("Enabled") == true then
			enabled += 1
			if slot:GetAttribute("ItemId") ~= nil then
				filled += 1
			end
		end
	end
	return enabled, filled
end

local function styleOf(owner: Player): (boolean, boolean)
	local paints = DataService.GetValue(owner, "paints") or {}
	local painted = false
	for _, field in { "wall", "floor", "trim", "accent" } do
		if type(paints[field]) == "string" and paints[field] ~= "" then
			painted = true
		end
	end
	local skins = DataService.GetValue(owner, "skins") or {}
	local skinned = false
	for _, field in { "shelf", "pedestal", "cashier" } do
		if type(skins[field]) == "string" and skins[field] ~= "" then
			skinned = true
		end
	end
	return painted, skinned
end

local function visitShop(owner: Player, runId: number)
	local plot = PlotService.GetPlot(owner)
	if plot == nil then
		return
	end
	local approach, door = pathPoint(plot, "Approach"), pathPoint(plot, "Door")
	if not (approach and door) then
		return
	end
	judging.owner, judging.greeted = owner, false
	Workspace:SetAttribute("CriticShopName", owner.DisplayName)
	notify(owner, "Critic", `🎩 {Critic.Name} is at YOUR shop! Go greet him (+{Critic.Weights.greet} pts)!`)
	-- everyone else: a Don Kritiko plate (docs/19); the owner gets the takeover card above
	for _, other in Players:GetPlayers() do
		if other ~= owner then
			Remotes.Announcement:FireClient(other, `🎩 {Critic.Name} is visiting {owner.DisplayName}'s shop!`, "Critic")
		end
	end
	local deadline = os.clock() + Critic.ShopTimeoutSeconds
	appearAt(approach, door)
	say(Critic.Greeting)
	local inside = door + (door - approach).Unit * 4
	walkTo(owner, inside)

	-- the best pedestal items, studied one by one
	local exhibits = exhibitsOf(owner, plot)
	local level = DataService.GetValue(owner, "level") or 1
	table.sort(exhibits, function(a, b)
		return CriticService.ItemPoints(a.rarity, a.stars, a.golden, level) > CriticService.ItemPoints(b.rarity, b.stars, b.golden, level)
	end)
	local floor = plot:FindFirstChild("Floor")
	local center = if floor and floor:IsA("BasePart") then floor.Position else door
	local rng = Random.new()
	for i = 1, math.min(Critic.MaxPedestals, #exhibits) do
		if tour.runId ~= runId or os.clock() > deadline or not Validate.isPlayer(owner) then
			break
		end
		local part = exhibits[i].part
		local base = part.Position - Vector3.new(0, part.Size.Y / 2, 0)
		local toward = (center - base) * Vector3.new(1, 0, 1)
		local stand = base + (if toward.Magnitude > 0.1 then toward.Unit else Vector3.new(0, 0, 1)) * 3.5
		walkTo(owner, stand)
		face(part.Position)
		say(`{Critic.Remarks[rng:NextInteger(1, #Critic.Remarks)]} {itemName(exhibits[i].itemId)}...`)
		task.wait(Critic.LookSeconds)
	end
	if #exhibits == 0 then
		say(Critic.EmptyPedestals)
		task.wait(Critic.LookSeconds)
	end
	say(Critic.Writing)
	task.wait(Critic.VerdictSeconds)
	if tour.runId ~= runId or not Validate.isPlayer(owner) then
		return
	end

	-- the verdict
	local displaySlots, displayFilled = countSlots(plot:FindFirstChild("DisplaySlots"))
	local exhibitSlots = select(1, countSlots(plot:FindFirstChild("ExhibitSlots")))
	local painted, skinned = styleOf(owner)
	local hrp = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local present = hrp ~= nil and HoursService ~= nil and HoursService.IsInsideShop(plot, hrp.Position)
	local waiting = select(1, InventoryService.CountWaitingBoxes(owner))
	local score, parts = CriticService.Score({
		level = level, exhibits = exhibits, exhibitSlots = exhibitSlots, displaySlots = displaySlots, displayFilled = displayFilled,
		waitingBoxes = waiting, painted = painted, skinned = skinned, present = present, greeted = judging.greeted,
	})
	local stars = CriticService.StarsFor(score)
	EventService.RecordCritic(owner, score, stars)

	-- mutations on the pedestal items
	local given = {}
	for _, m in CriticService.RollMutations(stars, exhibits, rng) do
		local item = InventoryService.Get(owner, m.uid)
		if item and InventoryService.Update(owner, m.uid, { mutation = m.mutation }) then
			local def = Mutations.BY_ID[m.mutation]
			table.insert(given, { itemId = item.itemId, mutation = m.mutation, name = Mutations.Name(m.mutation, itemName(item.itemId)), mult = def.mult })
		end
	end
	if #given > 0 and DisplayService then
		DisplayService.SyncSlots(owner)
	end
	local lines = Critic.Reviews[stars]
	local review = string.gsub(lines[rng:NextInteger(1, #lines)], "{name}", owner.DisplayName)
	Remotes.CriticVerdict:FireClient(owner, { stars = stars, score = score, parts = parts, review = review, mutations = given })
	say(`{string.rep("★", stars)} ({stars}/5)`) -- (the hollow ☆ is missing from the bubble font)
	notifyOthers(owner, `🎩 {Critic.Name} gave {owner.DisplayName}'s shop {string.rep("★", stars)}!`)
	log.info(owner.Name, "verdict", score, "pts", stars, "stars,", #given, "mutation(s)")
	task.wait(2)
	say("")
	walkTo(owner, approach)
end

-- ===== The tour (EventService) =====

local function runTour(runId: number)
	local def = Events.List.CriticVisit
	local owners = {}
	for _, player in Players:GetPlayers() do
		local level = DataService.GetValue(player, "level") or 0
		if PlotService.GetPlot(player) and level >= (def and def.minLevel or 1) then
			table.insert(owners, player)
		end
	end
	local rng = Random.new()
	for i = #owners, 2, -1 do
		local j = rng:NextInteger(1, i)
		owners[i], owners[j] = owners[j], owners[i]
	end
	log.info(`tour {runId}: {#owners} shop(s)`)
	for _, owner in owners do
		if tour.runId ~= runId then
			break
		end
		if Validate.isPlayer(owner) then
			local ok, err = pcall(visitShop, owner, runId)
			if not ok then
				warn("[CriticService] visit failed:", err)
			end
		end
	end
	judging.owner, judging.greeted = nil, false
	Workspace:SetAttribute("CriticShopName", nil)
	removeBody()
	if tour.runId == runId then
		tour.done = true
	end
end

function CriticService.StartTour(runId: number)
	tour.runId, tour.done = runId, false
	task.spawn(runTour, runId)
end

function CriticService.TourDone(runId: number): boolean
	return tour.runId == runId and tour.done
end

-- ===== Critic's Choice (until his next visit) =====

local function clearChoice()
	if choicePlot then
		local sign = choicePlot:FindFirstChild("CriticChoiceSign", true)
		if sign then
			sign:Destroy()
		end
		choicePlot:SetAttribute("CriticChoice", nil)
		choicePlot = nil
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("DF_CriticChoice", nil)
	end
end

-- The event ended (EventService.finish): the best shop (rank 1) becomes Critic's Choice. Also ends a tour still walking.
function CriticService.TourEnded(winnerUserId: number?)
	tour.runId += 1 -- any visit still running stops at its next check
	tour.done = true
	judging.owner = nil
	Workspace:SetAttribute("CriticShopName", nil)
	removeBody()
	clearChoice()
	local winner = winnerUserId and Players:GetPlayerByUserId(winnerUserId)
	local plot = winner and PlotService.GetPlot(winner)
	if not (winner and plot) then
		return
	end
	choicePlot = plot
	plot:SetAttribute("CriticChoice", true)
	winner:SetAttribute("DF_CriticChoice", true)
	-- Above the shop itself (2026-12-04, Ace: over the name sign it covered the shop's name): anchored to the Sign part, lifted
	-- above the top of the shop front (Facade), sized in studs so it reads as part of the building from across the street.
	local anchor = plot:FindFirstChild("Sign") or plot:FindFirstChild("Floor")
	if anchor and anchor:IsA("BasePart") then
		local gui = Instance.new("BillboardGui")
		gui.Name = "CriticChoiceSign"
		gui.Size = UDim2.fromScale(20, 4) -- studs
		gui.LightInfluence = 0
		gui.MaxDistance = 320
		local function place()
			local top = anchor.Position.Y + anchor.Size.Y / 2
			local facade = plot:FindFirstChild("Facade")
			if facade then
				for _, d in facade:GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 1 then
						top = math.max(top, d.Position.Y + d.Size.Y / 2)
					end
				end
			end
			gui.StudsOffsetWorldSpace = Vector3.new(0, top - anchor.Position.Y + 2.2, 0)
		end
		place()
		local facade = plot:FindFirstChild("Facade")
		if facade then -- a new shop theme swaps the front: follow its height
			local pending = false
			local function later()
				if not pending then
					pending = true
					task.delay(1, function()
						pending = false
						if gui.Parent then
							place()
						end
					end)
				end
			end
			facade.DescendantAdded:Connect(later)
			facade.DescendantRemoving:Connect(later)
		end
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(40, 26, 12)
		label.BackgroundTransparency = 0.1
		label.Text = Critic.ChoiceTitle
		label.TextColor3 = GOLD
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0.14, 0), UDim.new(0.14, 0)
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0.05, 0), UDim.new(0.05, 0)
		pad.Parent = label
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = label
		local stroke = Instance.new("UIStroke")
		stroke.Color = GOLD
		stroke.Thickness = 3
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = label
		label.Parent = gui
		gui.Parent = anchor
	end
	Remotes.Announcement:FireAllClients(`⭐ {winner.DisplayName}'s shop is {Critic.Name}'s CHOICE!`, "Critic")
	TownNews.Post(`{winner.DisplayName}'s shop got {Critic.Name}'s Choice!`, "critic")
	log.info(winner.Name, "is Critic's Choice")
end

function CriticService.Init(services)
	DataService = services.DataService
	InventoryService = services.InventoryService
	DisplayService = services.DisplayService
	EventService = services.EventService
	PlotService = services.PlotService
	HoursService = services.HoursService
	CustomerNpcService = services.CustomerNpcService
	log.info("Init")
end

function CriticService.Start()
	Players.PlayerRemoving:Connect(function(player)
		if judging.owner == player then
			judging.owner = nil -- the tour moves on by itself (the visit checks the owner is still here)
		end
		if choicePlot and choicePlot:GetAttribute("OwnerUserId") == player.UserId then
			clearChoice()
		end
	end)
	log.info(`Start: {Critic.Name} visits every {Critic.EveryNthDay} game days`)
end

-- Testing (DevTools `critic`): his tour now, through the normal event (5-min warning shortened to `warnSeconds`).
function CriticService.DebugStart(warnSeconds: number?): (boolean, string?)
	return EventService.StartNow("CriticVisit", warnSeconds or 5)
end

return CriticService
