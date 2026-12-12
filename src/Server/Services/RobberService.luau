-- RobberService.luau (ServerScriptService.Server.Services.RobberService)
-- Purpose: the night robber (WP8 + WP9, design in docs/14_Robber_Design.md; numbers in Shared/Config/Robber). On every N-th night a few
-- "Sneaky Visitor" NPCs walk to different online owners' shops, the shutter is lifted for them (HoursService.Breach), they take ONE item
-- from a shelf / pedestal (pedestals weigh more) and run. The owner bonks them 3 times with the walis tambo broom (no prompt): the item
-- comes back. If one escapes, the item is "Stolen" in server memory only (Lib/StolenItems; the item stays in the saved inventory, so no
-- data change) and can be reclaimed for a small fee at the Tanod post until the recovery window ends, then it simply returns.
-- Owner: Dev 2 (Dwayne) / Dev 1 (Ace). Depends on: Shared.Config.Robber, Shared.Hours, Lib.StolenItems, Lib.AccessGroups, DataService,
-- InventoryService, DisplayService, EconomyService, PlotService, HoursService, CustomerNpcService (walking helper), Remotes.Notify.
-- 2026-12-06 (Ace): the thief feels real. It looks like a bandit (beanie, domino mask, loot sack), SNEAKS in and looks around (bolts when the
-- owner comes close), picks the shutter lock, grabs with a jingle and a speech bubble, reacts to bonks, and dives into the canal with
-- a splash. Fixes: it no longer freezes after the grab (the escape route is worked out beforehand; the way out of the shop is
-- pathfound, not a straight line through the furniture), a bonk no longer sends it back to the shop door, and a stuck escape ends in a
-- puff of smoke (Robber.FleeGiveUpSeconds). All effects are server-made (replicate to everyone near): no client script.
-- No new remotes: reclaim is a server-side ProximityPrompt at the Tanod post, and the broom (walis tambo Tool, Sean 2026-11-29) is a server
-- Tool whose Activated fires here: every swing is checked (owner, distance, cooldown); a bonk freezes the robber for a moment and slows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")
local Workspace = game:GetService("Workspace")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local StolenItems = require(script.Parent.Parent.Lib.StolenItems)
local TownNews = require(script.Parent.Parent.Lib.TownNews)
local AccessGroups = require(script.Parent.Parent.Lib.AccessGroups)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Hours = require(ReplicatedStorage.Shared.Hours)
local Robber = require(ReplicatedStorage.Shared.Config.Robber)
local Townsfolk = require(ReplicatedStorage.Shared.Config.Townsfolk) -- its canal-level route corners are the escape spots
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Formulas = require(ReplicatedStorage.Shared.Formulas)

local RobberService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("RobberService", DEBUG)

local DataService, InventoryService, DisplayService, EconomyService, PlotService, HoursService, CustomerNpcService =
	nil, nil, nil, nil, nil, nil, nil

local LIFT = Vector3.new(0, 3, 0) -- markers sit on the floor; a rig stands above them (same as CustomerNpcService)
local FADE_TIME = 0.6
local PLAN_EVERY = 5 -- seconds between checks of the clock / expiry

type Stealable = { uid: string, kind: string, slot: number, itemId: string, stars: number?, golden: boolean? }
type Visit = {
	owner: Player,
	plot: Model,
	model: Model,
	humanoid: Humanoid,
	hits: number,
	lastHit: number,
	shooed: boolean, -- enough hits: the visit thread stops, the shoo thread sends the robber off
	fleeing: boolean, -- the dash after a shoo: the walk helpers may move again
	stolenUid: string?,
	stolenName: string?,
	speed: number, -- the speed it should run at when not stumbling (a bonk sets WalkSpeed 0 for a moment)
	stunUntil: number, -- os.clock() until which it stands still after a bonk
	-- where it is in the heist: "street" (sneaking in) -> "door" (picking the lock) -> "inside" -> "out" (running away). A bonk
	-- mid-run flees from WHERE IT IS: before, every flee went back to the shop door first (the robber "returned to the shop").
	stage: string,
	mode: string, -- "sneak" (slow, looks around) or "sprint" (spotted / running)
	fleeStarted: boolean,
	insidePoint: Vector3?, -- a few studs inside the door: the pathfinder walks there first, then a straight step through the door
	escape: Vector3?, -- the canal bank it will run to, worked out while it is busy so nothing freezes at the moment it runs
	escapeReady: boolean,
	sack: BasePart?, -- the loot sack on its back
	timedOut: boolean,
}

local visits: { [Player]: Visit } = {} -- one robber per shop at a time
-- How each player's recently stolen items came back ("free" = the window ran out, "bonk", "claimed"), so the Tanod can say WHY
-- nothing is waiting (Ace 2026-12-11, Task 6). Memory only, like StolenItems.
local recentBack: { [Player]: { { name: string, how: string, at: number } } } = {}
local RECENT_SECONDS = 600 -- how long the Tanod remembers a return
local CLAIM_COOLDOWN = 0.5 -- the prompt has no hold now (phone taps), so one claim per half second per player
local lastClaim: { [Player]: number } = {}
local escapeCache: { [Instance]: Vector3 | boolean } = {} -- per plot: the canal bank to run to (false = none in reach)
local lastPlannedNight: number? = nil
local folder: Folder? = nil

-- ===== Pure rules (also used by Tests/RobberCheck) =====

-- Which night is it? Night N starts at closing time of game day N and lasts until the shops open again. nil = daytime.
function RobberService.NightId(hour: number, day: number): number?
	if hour >= Hours.SHOP_CLOSE then
		return day
	elseif hour < Hours.SHOP_OPEN then
		return day - 1
	end
	return nil
end

function RobberService.IsRobberNight(nightId: number): boolean
	return nightId % Robber.EveryNthNight == 0
end

-- A shop is a possible target: the owner is past the first sessions and has more than one item out (the last item is never taken).
function RobberService.Eligible(level: number, stealableCount: number): boolean
	return level >= Robber.MinLevel and stealableCount >= Robber.MinStealable
end

-- Weighted pick: pedestal ("Exhibit") items weigh more than shelf ("Display") items. nil when nothing can be taken.
function RobberService.PickTarget(list: { Stealable }, rng: Random): Stealable?
	local total = 0
	for _, entry in list do
		total += Robber.TargetWeights[entry.kind] or 1
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for _, entry in list do
		roll -= Robber.TargetWeights[entry.kind] or 1
		if roll <= 0 then
			return entry
		end
	end
	return list[#list]
end

function RobberService.Fee(itemId: string, stars: number?, golden: boolean?): number
	local price = Formulas.quickSellPrice(itemId, stars or 1, golden)
	return math.max(Robber.FeeMin, math.floor(price * Robber.FeeFraction + 0.5))
end

function RobberService.RecoverySeconds(itemId: string): number
	local item = Items[itemId]
	if item and table.find(Robber.LongRarities, item.rarity) then
		return Robber.LongRecoverySeconds
	end
	return Robber.RecoverySeconds
end

-- ===== Helpers =====

-- kind = a Config/Notifications kind (docs/19): "Robber" = the takeover card, "Danger" = red toasts, "Good", "Problem"
local function notify(player: Player, text: string, kind: string?)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, kind or "Info", text)
	end
end

local function itemName(itemId: string): string
	local item = Items[itemId]
	return if item then item.name else itemId
end

-- 245 -> "4:05" (the time left before a stolen item comes back for free)
local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function rememberBack(player: Player, name: string, how: string)
	local list = recentBack[player] or {}
	recentBack[player] = list
	table.insert(list, { name = name, how = how, at = os.clock() })
	while #list > 5 do
		table.remove(list, 1)
	end
end

-- Hands back every stolen item whose window ran out (free), with one message. Used by the sweep and before a claim, so the Tanod
-- never says "nothing waiting" in the few seconds before the sweep's own message.
local function returnExpired(player: Player)
	for _, back in StolenItems.TakeExpired(player) do
		rememberBack(player, itemName(back.itemId), "free")
		notify(player, `Your {itemName(back.itemId)} found its way back to your inventory, for free.`, "Good")
		log.info(player.Name, "stolen item expired, returned:", back.itemId)
	end
end

local function pathPoint(plot: Instance, name: string): Vector3?
	local path = plot:FindFirstChild("CustomerPath")
	local part = path and path:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part.Position else nil
end

local function plotIndexOf(plot: Instance): number?
	return tonumber(string.match(plot.Name, "^Plot(%d+)$"))
end

-- Everything on this owner's shelves and pedestals that a robber could take.
local function stealableItems(owner: Player): { Stealable }
	local out = {}
	local inventory = DataService.GetValue(owner, "inventory") or {}
	for uid, item in inventory do
		local displayed, exhibited = item.state == "Displayed", item.state == "Exhibited"
		local story = Items[item.itemId] ~= nil and Items[item.itemId].story == true -- the intro lantern (docs/24) is never stolen
		if (displayed or exhibited) and type(item.slot) == "number" and not story and not StolenItems.Is(owner, uid) then
			if exhibited or not DisplayService.IsReservedAt(owner, item.slot) then
				table.insert(out, {
					uid = uid, kind = if exhibited then "Exhibit" else "Display", slot = item.slot,
					itemId = item.itemId, stars = item.stars, golden = item.golden,
				})
			end
		end
	end
	return out
end

-- Where to stand to reach a slot: the shelf's / pedestal's StandSpot attachment (as customers do), else the first browse point.
local function standPoint(plot: Instance, entry: Stealable): Vector3?
	local slots = plot:FindFirstChild(if entry.kind == "Exhibit" then "ExhibitSlots" else "DisplaySlots")
	local slot = slots and slots:FindFirstChild((if entry.kind == "Exhibit" then "Exhibit" else "Slot") .. entry.slot)
	local piece = slot and slot:GetAttribute("Piece")
	for _, holderName in { "Shelves", "Pedestals" } do
		local holder = plot:FindFirstChild(holderName)
		local part = holder and piece ~= nil and holder:FindFirstChild(tostring(piece))
		local spot = part and part:FindFirstChild("StandSpot")
		if part and part:IsA("BasePart") and spot and spot:IsA("Attachment") then
			return Vector3.new(spot.WorldPosition.X, part.Position.Y - part.Size.Y / 2, spot.WorldPosition.Z)
		end
	end
	return pathPoint(plot, "Browse1")
end

-- ===== A thief that feels real: look, voice and little show-offs (Ace 2026-12-06) =====
-- Everything here is made on the server (sounds, speech bubbles, parts), so it replicates to everyone near and needs no client script.

local fxRng = Random.new()

local function pick(list: { string }): string
	return list[fxRng:NextInteger(1, #list)]
end

-- A 3D sound everyone near hears: parented to `where`, removed when done. Ids and volumes are in Config/Robber.Sounds.
local function sfx(name: string, where: Instance?)
	local spec = Robber.Sounds[name]
	if spec == nil or where == nil then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. spec.id
	sound.Volume = spec.volume or 0.8
	sound.PlaybackSpeed = if spec.pitch then fxRng:NextNumber(spec.pitch[1], spec.pitch[2]) else 1
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = 10
	sound.RollOffMaxDistance = spec.range or 90
	sound.Parent = where
	sound:Play()
	task.delay(spec.stopAfter or 4, function()
		sound:Destroy()
	end)
end

-- A speech bubble over its head (one at a time).
local function say(model: Model, text: string, seconds: number?)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local old = head:FindFirstChild("RobberSpeech")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobberSpeech"
	gui.Size = UDim2.fromOffset(150, 38)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 252, 240)
	label.BackgroundTransparency = 0.05
	label.TextColor3 = Color3.fromRGB(60, 40, 90)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 10)
	gui.Parent = head
	task.delay(seconds or 1.6, function()
		gui:Destroy()
	end)
end

local function burst(parent: BasePart, texture: string, color: Color3, count: number, speed: number, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = parent
	emitter:Emit(count)
	task.delay(1.5, function()
		emitter:Destroy()
	end)
end

-- The bandit look: a dark beanie with a pom-pom, a domino mask and a loot sack on its back (cartoon, not scary). Plain welded
-- parts built in code, so there is nothing to keep in Studio. Returns the sack (it bulges when the loot goes in).
function RobberService._dress(model: Model, group: string?): BasePart?
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	local function add(name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material, on: Instance, offset: CFrame): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size
		part.Color = color
		part.Material = material
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if group then
			part.CollisionGroup = group
		end
		part.CFrame = (on :: BasePart).CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = on :: BasePart
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
		return part
	end
	if head and head:IsA("BasePart") then
		add("BanditBeanie", Enum.PartType.Ball, Vector3.new(2.2, 1.5, 2.2), Color3.fromRGB(46, 38, 70), Enum.Material.Fabric, head, CFrame.new(0, 0.38, 0.04))
		add("BanditPom", Enum.PartType.Ball, Vector3.new(0.55, 0.55, 0.55), Color3.fromRGB(235, 200, 90), Enum.Material.Fabric, head, CFrame.new(0, 1.18, 0))
		add("BanditMask", Enum.PartType.Block, Vector3.new(1.18, 0.34, 0.12), Color3.fromRGB(24, 22, 30), Enum.Material.SmoothPlastic, head, CFrame.new(0, 0.12, -0.56))
	end
	local sack: BasePart? = nil
	if torso and torso:IsA("BasePart") then
		sack = add("LootSack", Enum.PartType.Ball, Vector3.new(1.7, 2.0, 1.5), Color3.fromRGB(176, 140, 92), Enum.Material.Fabric, torso, CFrame.new(0, 0.25, 1.0))
		add("SackKnot", Enum.PartType.Ball, Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(150, 116, 74), Enum.Material.Fabric, torso, CFrame.new(0, 1.45, 1.0))
	end
	return sack
end

-- The head turns left, right, then front again (the neck joint, so everyone sees it); the caller stands still meanwhile.
local function lookAround(model: Model, seconds: number)
	local neck = model:FindFirstChild("Neck", true)
	if not (neck and neck:IsA("Motor6D")) or not neck.Part0 or neck.Part0.Name ~= "UpperTorso" then
		task.wait(seconds)
		return
	end
	local base = neck.C0
	local sign = if fxRng:NextNumber() < 0.5 then 1 else -1
	local step = seconds / 3
	for _, yaw in { 55 * sign, -55 * sign, 0 } do
		local tween = TweenService:Create(neck, TweenInfo.new(step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { C0 = base * CFrame.Angles(0, math.rad(yaw), 0) })
		tween:Play()
		tween.Completed:Wait()
	end
end

-- "dizzy": stars over its head while it is stunned by a bonk.
local function dizzy(model: Model, seconds: number)
	local head = model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobberDizzy"
	gui.Size = UDim2.fromOffset(60, 60)
	gui.StudsOffset = Vector3.new(0, 1.9, 0)
	gui.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = "💫"
	label.Parent = gui
	gui.Parent = head
	TweenService:Create(label, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Rotation = 360 }):Play()
	task.delay(seconds, function()
		gui:Destroy()
	end)
end

local function buildBody(owner: Player, plotIndex: number, at: Vector3): (Model?, Humanoid?, BasePart?)
	local templates = ServerStorage:FindFirstChild("NPCs")
	local template = templates and (templates:FindFirstChild(Robber.NpcTemplate) or templates:FindFirstChildWhichIsA("Model"))
	if not (template and template:IsA("Model")) then
		return nil, nil
	end
	local model = template:Clone()
	model.Name = "SneakyVisitor_" .. owner.UserId
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or model.PrimaryPart == nil then
		model:Destroy()
		return nil, nil
	end
	humanoid.DisplayName = Robber.DisplayName
	humanoid.WalkSpeed = Robber.SneakSpeed
	-- the owner's collision group passes THIS shop's shutter (AccessGroups); everyone else's shutter stays solid for everyone
	local group = AccessGroups.characterGroup(false, plotIndex)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
	local glow = Instance.new("Highlight") -- only a thin purple outline (it used to glow like a ghost): the bandit look does the talking
	glow.FillTransparency = 1
	glow.OutlineColor = Color3.fromRGB(190, 150, 255)
	glow.OutlineTransparency = 0.35
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = model
	model:PivotTo(CFrame.new(at + LIFT))
	local sack = RobberService._dress(model, group)
	model.Parent = folder
	model.PrimaryPart:SetNetworkOwner(nil)
	if CustomerNpcService and CustomerNpcService._startAnimations then
		CustomerNpcService._startAnimations(model, humanoid)
	end
	return model, humanoid, sack
end

local function fadeOut(model: Model)
	for _, d in model:GetDescendants() do
		if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
			TweenService:Create(d, TweenInfo.new(FADE_TIME), { Transparency = 1 }):Play()
		end
	end
	task.wait(FADE_TIME)
end

-- One straight MoveTo (used at the shutter, where the pathfinder would see a wall). Returns reached.
local function moveDirect(visit: Visit, target: Vector3, timeout: number): boolean
	local finished, success = false, false
	local connection = visit.humanoid.MoveToFinished:Connect(function(ok)
		finished, success = true, ok
	end)
	visit.humanoid:MoveTo(target)
	local started = os.clock()
	while not finished and os.clock() - started < timeout and (visit.fleeing or not visit.shooed) do
		task.wait(0.1)
	end
	connection:Disconnect()
	return finished and success
end

-- Pathfinding walk (CustomerNpcService's helper, as an exit so a blocked route never calls CustomerService.Leave).
-- A bonk freezes the robber mid-walk; the walk helper can then see a "blocked" route and give up, which made the robber skip to the
-- end of its escape and vanish (Sean 2026-11-29: "it can't be hit"). So a walk that fails during / just after a stun waits the stun out
-- and goes again (a few times), instead of ending the run.
local function walkPath(visit: Visit, target: Vector3): boolean
	local npc = { id = "robber", player = visit.owner, model = visit.model, humanoid = visit.humanoid, gone = false }
	for _ = 1, 4 do
		if (visit.shooed and not visit.fleeing) or visit.model.Parent == nil then
			return false
		end
		if CustomerNpcService._walkTo(npc, target, true) then
			return true
		end
		if os.clock() > visit.stunUntil + 0.5 then
			return false -- a real dead end, not a bonk
		end
		task.wait(math.max(0, visit.stunUntil - os.clock()) + 0.1)
	end
	return false
end

-- ===== One visit =====

-- How a robber leaves the world: "canal" = a splash dive into the water; "puff" = a puff of smoke (an escape that got stuck);
-- anything else = a plain fade.
local function endVisit(visit: Visit, how: string?)
	if visits[visit.owner] == visit then -- never wipe a newer visit of the same owner
		visits[visit.owner] = nil
	end
	local model = visit.model
	if model.Parent then
		local root = model.PrimaryPart
		if root and how == "canal" then
			sfx("splash", root)
			burst(root, "rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(190, 225, 255), 16, 14, 2.4)
			root.Anchored = true
			local from = model:GetPivot()
			for i = 1, 10 do -- a quick dive: it drops below the water line
				model:PivotTo(from * CFrame.new(0, -0.35 * i, 0))
				task.wait(0.03)
			end
		elseif root and how == "puff" then
			burst(root, "rbxasset://textures/particles/smoke_main.dds", Color3.fromRGB(235, 225, 205), 18, 8, 3)
		end
		fadeOut(model)
		model:Destroy()
	end
end

-- Canal-level corners of the scanned townsfolk routes: known walkable ground right by the water (built once).
local canalCorners: { Vector3 }? = nil
local function getCanalCorners(): { Vector3 }
	if canalCorners == nil then
		canalCorners = {}
		for _, text in Townsfolk.Routes do
			for triple in string.gmatch(text, "[^;]+") do
				local x, y, z = string.match(triple, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
				if x and tonumber(y) < Robber.CanalMaxY then
					table.insert(canalCorners :: { Vector3 }, Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
				end
			end
		end
	end
	return canalCorners :: { Vector3 }
end

-- The nearest canal bank this robber can really run to from `from`: nearest corners first, each checked with the pathfinder, the
-- run must be at most Robber.CanalMaxRunStuds long. nil = no canal in reach (the robber runs for the street instead).
function RobberService.PickEscape(from: Vector3): Vector3?
	local corners = table.clone(getCanalCorners())
	table.sort(corners, function(a, b)
		return (a.X - from.X) ^ 2 + (a.Z - from.Z) ^ 2 < (b.X - from.X) ^ 2 + (b.Z - from.Z) ^ 2
	end)
	for i = 1, math.min(#corners, Robber.CanalCandidates) do
		local path = PathfindingService:CreatePath({ AgentRadius = 1.8, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6 })
		local ok = pcall(function()
			path:ComputeAsync(from + LIFT, corners[i] + LIFT)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local length, previous = 0, nil
			for _, waypoint in path:GetWaypoints() do
				if previous then
					length += (waypoint.Position - previous).Magnitude
				end
				previous = waypoint.Position
			end
			if length <= Robber.CanalMaxRunStuds then
				return corners[i]
			end
		end
	end
	return nil
end

-- Works out the canal bank to run to (once per plot, cached) in the background while the robber is busy sneaking in, so nothing
-- freezes at the moment it runs: PickEscape asks the pathfinder up to 8 times in a row, which used to happen with the robber
-- standing still right after the grab.
local function prepareEscape(visit: Visit, from: Vector3)
	task.spawn(function()
		local cached = escapeCache[visit.plot]
		if cached == nil then
			cached = RobberService.PickEscape(from) or false
			escapeCache[visit.plot] = cached
		end
		visit.escape = if typeof(cached) == "Vector3" then cached else nil
		visit.escapeReady = true
	end)
end

-- Runs away: out through the door (only if it is still inside), then to the canal bank worked out beforehand (or the street if no
-- canal is in reach), at FleeSpeed. Returns the kind of place it ran to ("canal" / "street") for the log.
local function runAway(visit: Visit, door: Vector3?, approach: Vector3?, street: Vector3?, shooDash: boolean?): string
	visit.fleeStarted = true
	-- every bonk so far keeps it slower (Broom.SlowPerHit per hit); the dash after the last bonk is a silly sprint
	visit.speed = if shooDash then Robber.FleeSpeed * 1.2 else math.max(8, Robber.FleeSpeed * Robber.Broom.SlowPerHit ^ visit.hits)
	if shooDash or os.clock() >= visit.stunUntil then -- a stumbling robber gets its speed back when the stun ends
		visit.humanoid.WalkSpeed = visit.speed
	end
	-- Still inside the shop: leave THROUGH the door. The way to a point just inside the door is walked with the pathfinder (a straight
	-- line from a shelf runs into the furniture and the robber froze there); only the last steps through the shutter are straight.
	-- A robber that is already outside runs for the canal from where it stands (before, a bonk sent it back to the shop door first).
	if visit.stage == "inside" then
		-- The shutter only stays up for Robber.BreachSeconds from the break-in; three bonks (2 s of stun each) plus the heist can
		-- outlast it, and a robber inside a closed shutter is stuck for good (the "freeze in the shop"). So lift it again for the way out.
		if not HoursService.IsBreached(visit.plot) and HoursService.Breach(visit.plot, Robber.BreachSeconds) then
			sfx("creak", visit.plot:FindFirstChild("ShopShutter") or visit.model.PrimaryPart)
		end
		if visit.insidePoint then
			walkPath(visit, visit.insidePoint)
		end
		if door then
			moveDirect(visit, door, 6)
		end
		if approach then
			moveDirect(visit, approach, 6)
		end
	end
	visit.stage = "out"
	local waited = 0
	while not visit.escapeReady and waited < 2 and visit.model.Parent do -- normally ready long ago
		task.wait(0.1)
		waited += 0.1
	end
	if visit.escape and walkPath(visit, visit.escape) then
		return "canal"
	end
	if street then
		walkPath(visit, street)
	end
	return "street"
end

-- runAway with a safety net: if the escape is stuck for Robber.FleeGiveUpSeconds, the robber vanishes in a puff of smoke instead of
-- standing there forever.
local function flee(visit: Visit, door: Vector3?, approach: Vector3?, street: Vector3?, shooDash: boolean?): string
	local done = false
	task.delay(Robber.FleeGiveUpSeconds, function()
		if not done and visit.model.Parent then
			visit.timedOut = true
			log.info(visit.owner.Name, "escape was stuck: the robber vanishes in a puff of smoke")
			endVisit(visit, "puff")
		end
	end)
	local kind = runAway(visit, door, approach, street, shooDash)
	done = true
	return kind
end

-- The visit thread ends here; after a shoo the shoo thread owns the ending (the dash back to the street), so do nothing.
local function finish(visit: Visit, how: string?)
	if not visit.shooed then
		endVisit(visit, how)
	end
end

-- While it sneaks in (street, then inside the shop) a helper thread lets it look around now and then and makes it bolt the moment the
-- owner gets close: slow = a fair chance for the owner to get back, fast = tension once it is spotted.
local function sneakController(visit: Visit)
	task.spawn(function()
		local function nextLook(): number
			return os.clock() + fxRng:NextNumber(Robber.LookAroundEvery[1], Robber.LookAroundEvery[2])
		end
		local lookAt = nextLook()
		while visit.model.Parent and not visit.shooed and not visit.fleeStarted and visit.stolenUid == nil and visit.stage ~= "out" do
			task.wait(0.2)
			if os.clock() < visit.stunUntil then
				continue
			end
			local character = visit.owner.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			local root = visit.model.PrimaryPart
			if visit.mode == "sneak" and hrp and root and (hrp.Position - root.Position).Magnitude < Robber.SpotRange then
				visit.mode = "sprint" -- spotted!
				visit.speed = Robber.WalkSpeed
				if visit.stage ~= "door" then
					visit.humanoid.WalkSpeed = visit.speed
				end
				say(visit.model, pick(Robber.Lines.spotted), 1.4)
			elseif visit.mode == "sneak" and visit.stage ~= "door" and os.clock() >= lookAt then
				lookAt = nextLook()
				visit.humanoid.WalkSpeed = 0 -- it stands still while it looks
				lookAround(visit.model, Robber.LookAroundSeconds)
				if visit.mode == "sneak" and not visit.fleeStarted and os.clock() >= visit.stunUntil then
					visit.humanoid.WalkSpeed = visit.speed
				end
			end
		end
	end)
end

local function faceTowards(model: Model, target: Vector3)
	local pivot = model:GetPivot().Position
	model:PivotTo(CFrame.lookAt(pivot, Vector3.new(target.X, pivot.Y, target.Z)))
end

-- The loot goes in the sack: a coin jingle, a sparkle, the sack bulges, a happy line.
local function grabEffects(visit: Visit)
	local root = visit.model.PrimaryPart
	sfx("grab", root)
	say(visit.model, pick(Robber.Lines.grab), 1.6)
	local sack = visit.sack
	if sack and sack.Parent then
		TweenService:Create(sack, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = sack.Size * 1.2 }):Play()
		burst(sack, "rbxasset://textures/particles/sparkles_main.dds", Color3.fromRGB(255, 220, 110), 14, 9, 0.7)
	end
end

local function runVisit(visit: Visit)
	local owner, plot = visit.owner, visit.plot
	local door, approach, street = pathPoint(plot, "Door"), pathPoint(plot, "Approach"), pathPoint(plot, "StreetEntry")
	local deadline = os.clock() + Robber.LeaveGiveUpSeconds * 3
	local function alive(): boolean
		return Validate.isPlayer(owner) and visit.model.Parent ~= nil and not visit.shooed and os.clock() < deadline
	end
	if door and approach then
		visit.insidePoint = door + (door - approach).Unit * 4
	end

	notify(owner, `💜 A sneaky visitor is near your shop! Hurry back, take out your {Robber.Broom.ToolName} and bonk them {Robber.ShooHits} times!`, "Robber")
	task.wait(Robber.WarnSeconds) -- a fair warning: the robber loiters in the street while the owner gets back
	if not alive() then
		return finish(visit)
	end
	sneakController(visit)
	if approach then
		-- sneak up to the shop; if the pathfinder finds no way, a straight dash; if that fails too it gives up (it used to vanish
		-- without a word after the owner had been told to hurry back)
		local arrived = walkPath(visit, approach)
		if not arrived and alive() then
			arrived = moveDirect(visit, approach, 12)
		end
		if not arrived then
			if alive() then
				notify(owner, "💨 The sneaky visitor got lost and gave up!", "Good")
			end
			return finish(visit)
		end
	end
	visit.stage = "door"
	if alive() and door and approach then
		-- pick the lock (3 clicks and a whisper), the shutter creaks up for a moment (HoursService), a peek inside, then in
		local root = visit.model.PrimaryPart
		visit.humanoid.WalkSpeed = 0
		faceTowards(visit.model, door)
		say(visit.model, pick(Robber.Lines.lockpick), Robber.LockpickSeconds)
		for _ = 1, 3 do
			sfx("lockpick", root)
			task.wait(Robber.LockpickSeconds / 3)
		end
		if alive() and HoursService.Breach(plot, Robber.BreachSeconds) then
			sfx("creak", plot:FindFirstChild("ShopShutter") or root)
			notify(owner, "🔔 Your shop's shutter is being pried open!", "Danger")
		end
		task.wait(Robber.PeekSeconds)
		if os.clock() >= visit.stunUntil then
			visit.humanoid.WalkSpeed = visit.speed
		end
		local inside = visit.insidePoint :: Vector3
		if not (moveDirect(visit, door, 8) and moveDirect(visit, inside, 8)) then
			return finish(visit)
		end
		visit.stage = "inside"
	end

	-- choose now (the shelves may have changed since the planning), walk to it and "work" for a moment
	local target = if alive() then RobberService.PickTarget(stealableItems(owner), Random.new()) else nil
	if target and #stealableItems(owner) >= Robber.MinStealable then
		local stand = standPoint(plot, target)
		if stand and walkPath(visit, stand) and alive() then
			say(visit.model, pick(Robber.Lines.eye), 1.4)
			task.wait(Robber.GrabSeconds)
			if alive() then
				local ok, _, uid = DisplayService.RemoveFromSlot(owner, target.kind, target.slot)
				if ok and uid then
					visit.stolenUid = uid
					visit.stolenName = itemName(target.itemId)
					local seconds = RobberService.RecoverySeconds(target.itemId)
					StolenItems.Add(owner, uid, target.itemId, RobberService.Fee(target.itemId, target.stars, target.golden), seconds)
					notify(owner, `💜 They took your {visit.stolenName}! Catch them before they get away!`, "Danger")
					log.info(owner.Name, "robbed:", target.itemId, "recovery", seconds, "s")
					grabEffects(visit)
					-- one quick suspicious look round, then it bolts
					visit.humanoid.WalkSpeed = 0
					lookAround(visit.model, 0.7)
				end
			end
		end
	end

	-- run for the canal / street. A shoo at any point ends the visit via the shoo handler.
	local ranTo = "none"
	if not visit.shooed then
		say(visit.model, pick(Robber.Lines.flee), 1.4)
		ranTo = flee(visit, door, approach, street)
	end
	if not visit.shooed and visit.stolenUid and Validate.isPlayer(owner) then
		local fee, left = nil, nil
		for _, entry in StolenItems.List(owner) do
			if entry.uid == visit.stolenUid then
				fee, left = entry.fee, entry.secondsLeft
			end
		end
		local where = if ranTo == "canal" then "canal" else "crowd"
		if fee and left then
			notify(owner, `💨 They jumped into the {where} with your {visit.stolenName}! Claim it at the Tanod post {Robber.Post.Where} for ${fee} in the next {clock(left)}, or wait and it comes back to your inventory for free.`, "Danger")
		else
			-- the window already ran out during the chase: the sweep / a claim hands it back for free
			notify(owner, `💨 They jumped into the {where} with your {visit.stolenName}, but it's coming back to your inventory for free.`, "Danger")
		end
		log.info(owner.Name, "robber escaped with", visit.stolenUid, "via the", ranTo)
		sfx("whistle", Workspace:FindFirstChild(Robber.Post.Name)) -- the Tanod blows the whistle
	end
	finish(visit, if ranTo == "canal" then "canal" else nil)
end

-- A bonk freezes the robber in place for Broom.StunSeconds (root anchored + WalkSpeed 0; a little puff of dust shows it), then it
-- runs on, a bit slower each time (Broom.SlowPerHit), so the owner can catch up for the next bonk.
local function unfreeze(visit: Visit)
	local root = visit.model.PrimaryPart
	if root and root.Anchored then
		root.Anchored = false
		-- THE freeze after a bonk: un-anchoring hands the rig's physics to a nearby client (the owner chasing it), and then the
		-- server's MoveTo no longer drives it: the robber stands still (MoveDirection 0) for good. Take the physics back.
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
end

local function stun(visit: Visit)
	local root = visit.model.PrimaryPart
	visit.stunUntil = os.clock() + Robber.Broom.StunSeconds
	visit.speed = math.max(8, visit.speed * Robber.Broom.SlowPerHit)
	visit.humanoid.WalkSpeed = 0
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		local puff = Instance.new("ParticleEmitter")
		puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
		puff.Color = ColorSequence.new(Color3.fromRGB(235, 225, 205))
		puff.Size = NumberSequence.new(1.2, 2.4)
		puff.Transparency = NumberSequence.new(0.3, 1)
		puff.Lifetime = NumberRange.new(0.4, 0.7)
		puff.Speed = NumberRange.new(4, 7)
		puff.SpreadAngle = Vector2.new(180, 180)
		puff.Enabled = false
		puff.Parent = root
		puff:Emit(14)
		task.delay(1, function()
			puff:Destroy()
		end)
	end
	task.delay(Robber.Broom.StunSeconds, function()
		if os.clock() >= visit.stunUntil and visit.model.Parent and not (visit.shooed and not visit.fleeing) then
			unfreeze(visit)
			visit.humanoid.WalkSpeed = visit.speed
		end
	end)
end

-- One broom bonk on the robber (server checks who, how far, how fast). Enough bonks: the robber drops the item and runs.
-- Returns "hit", "far" (too far, but close enough for the "Get closer!" hint) or nil.
local function hitRobber(visit: Visit, tapper: Player): string?
	if tapper ~= visit.owner or visit.shooed or not Validate.isPlayer(tapper) then
		return nil
	end
	local root = visit.model.PrimaryPart
	local character = tapper.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and hrp) then
		return nil
	end
	local distance = (hrp.Position - root.Position).Magnitude
	if distance > Robber.Broom.Range then
		return if distance <= Robber.Broom.HintRange then "far" else nil
	end
	local now = os.clock()
	if now - visit.lastHit < Robber.Broom.Cooldown then
		return nil
	end
	visit.lastHit = now
	visit.hits += 1
	sfx("bonk", root)
	if visit.hits < Robber.ShooHits then
		stun(visit)
		say(visit.model, pick(Robber.Lines.bonk), 1.3)
		dizzy(visit.model, Robber.Broom.StunSeconds)
		notify(tapper, `🧹 Bonk! ({visit.hits}/{Robber.ShooHits}) Again, quick!`)
		return "hit"
	end
	visit.shooed = true
	unfreeze(visit)
	visit.humanoid:MoveTo(root.Position)
	say(visit.model, pick(Robber.Lines.shoo), 1.4)
	if visit.stolenUid then
		StolenItems.Remove(visit.owner, visit.stolenUid) -- the item was never lost from the saved inventory
		rememberBack(visit.owner, visit.stolenName or "item", "bonk")
		notify(tapper, `✨ Bonk! They dropped your {visit.stolenName}! It's back in your inventory.`, "Good")
	else
		notify(tapper, "✨ Bonk! The sneaky visitor ran away empty handed!", "Good")
	end
	log.info(tapper.Name, "bonked the robber away", visit.stolenUid and "(item returned)" or "(nothing taken)")
	TownNews.Post(`{tapper.DisplayName} bonked a sneaky visitor out of the shop!`, "robber")
	task.spawn(function()
		-- a quick, silly dash to the canal (or the street) from WHERE IT STANDS (only a robber still inside leaves through the door),
		-- then gone: a splash into the canal, or smoke if the escape gets stuck
		local plot = visit.plot
		visit.fleeing = true -- the walk helpers may move again
		local kind = flee(visit, pathPoint(plot, "Door"), pathPoint(plot, "Approach"), pathPoint(plot, "StreetEntry"), true)
		endVisit(visit, if kind == "canal" then "canal" else nil)
	end)
	return "hit"
end

-- ===== The broom (walis tambo Tool) =====
-- Built in code (a wooden handle, a binding and a straw fan), so there is nothing to keep in Studio.

local BROOM_ATTRIBUTE = "RobberBroom"
local lastSwing: { [Player]: number } = {}
local lastHint: { [Player]: number } = {} -- the "Get closer!" toast, at most every 2 s

-- How the broom sits in the hand: the pole runs along the handle's Z axis, the hand near the top (Z = +1.0), the straw at the bottom
-- (-Z), held bristles-down like a real walis. The swing tweens Grip: REST -> BACK (raised) -> SWING (slammed down) -> REST.
-- Measured in Play (2026-11-29): around the grip's X axis a NEGATIVE turn lifts the broom forward / up, positive drops it down.
-- 0 = hanging straight down, -90 = pointing forward, -180 = straight up. Sean 2026-11-29: held UPRIGHT (the straw went into the floor
-- when it pointed down): at rest it stands up, a little forward, straw over the head; a bonk tips it back over the shoulder and
-- slams it forward to about shoulder height, never near the floor.
local GRIP_BASE = CFrame.new(0, 0, 1.0) * CFrame.fromMatrix(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
local GRIP_REST = GRIP_BASE * CFrame.Angles(math.rad(-155), 0, 0) -- upright, a little forward
local GRIP_BACK = GRIP_BASE * CFrame.Angles(math.rad(-200), 0, 0) -- tipped back over the shoulder (wind-up)
local GRIP_SWING = GRIP_BASE * CFrame.Angles(math.rad(-80), 0, 0) -- slammed forward (the bonk)
local swinging: { [Tool]: boolean } = {}

-- The swing everyone sees (Sean 2026-11-29: "fix the animation"): the broom tips back, sweeps forward hard through the bonk and
-- eases back to rest (Tool.Grip tweens on the server, so it replicates), plus Roblox's own arm slash (the "toolanim" value).
local function playSwing(tool: Tool)
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	if swinging[tool] then
		return
	end
	swinging[tool] = true
	task.spawn(function()
		local back = TweenService:Create(tool, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Grip = GRIP_BACK })
		back:Play()
		back.Completed:Wait()
		local sweep = TweenService:Create(tool, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Grip = GRIP_SWING })
		sweep:Play()
		sweep.Completed:Wait()
		local home = TweenService:Create(tool, TweenInfo.new(0.22, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Grip = GRIP_REST })
		home:Play()
		home.Completed:Wait()
		swinging[tool] = nil
	end)
end

local function onSwing(player: Player, tool: Tool)
	local now = os.clock()
	if now - (lastSwing[player] or -10) < Robber.Broom.Cooldown then
		return
	end
	lastSwing[player] = now
	playSwing(tool)
	local visit = visits[player]
	if visit and visit.model.Parent then
		if hitRobber(visit, player) == "far" and now - (lastHint[player] or -10) > 2 then
			lastHint[player] = now
			notify(player, "🧹 Missed! Get closer to the sneaky visitor!", "Problem")
		end
	end
end

local function broomPart(tool: Tool, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	if shape then
		part.Shape = shape
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = tool
	return part
end

-- A walis tambo (soft broom): a slim bamboo-coloured handle, a red-and-gold binding, and a wide fan of straw blades that splay out
-- (each blade turned a little more), with a few darker tips. Built in code: nothing to keep in Studio. ~12 small parts.
local function makeBroom(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = Robber.Broom.ToolName
	tool.ToolTip = "Bonk a sneaky visitor!"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = GRIP_REST
	tool:SetAttribute(BROOM_ATTRIBUTE, true)
	local POLE = 2.6
	local handle = broomPart(tool, "Handle", Vector3.new(0.26, 0.26, POLE), Color3.fromRGB(196, 150, 92), Enum.Material.Wood)
	local function attach(part: BasePart, offset: CFrame)
		part.CFrame = handle.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end
	local bottom = -POLE / 2
	-- the binding: a red wrap with a thin gold band on each side, where the straw starts
	attach(broomPart(tool, "Binding", Vector3.new(0.7, 0.46, 0.46), Color3.fromRGB(196, 48, 48), Enum.Material.Fabric, Enum.PartType.Cylinder),
		CFrame.new(0, 0, bottom - 0.25) * CFrame.Angles(0, math.rad(90), 0))
	for i, z in { bottom + 0.12, bottom - 0.62 } do
		attach(broomPart(tool, "Band" .. i, Vector3.new(0.12, 0.5, 0.5), Color3.fromRGB(232, 184, 72), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder),
			CFrame.new(0, 0, z) * CFrame.Angles(0, math.rad(90), 0))
	end
	-- the straw fan: blades hang from the binding and splay sideways (around the handle's Y axis), longer in the middle
	local STRAW = { Color3.fromRGB(226, 196, 122), Color3.fromRGB(214, 180, 104), Color3.fromRGB(234, 206, 138) }
	local angles = { -26, -16, -6, 6, 16, 26 }
	for i, angle in angles do
		local length = 1.7 - math.abs(angle) / 80
		local blade = broomPart(tool, "Straw" .. i, Vector3.new(0.34, 0.16, length), STRAW[(i % #STRAW) + 1], Enum.Material.Fabric)
		attach(blade, CFrame.new(0, 0, bottom - 0.45) * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, 0, -length / 2))
	end
	-- a soft middle bundle so the fan reads as full, not as separate sticks
	attach(broomPart(tool, "Bundle", Vector3.new(0.9, 0.26, 1.3), Color3.fromRGB(220, 188, 112), Enum.Material.Fabric),
		CFrame.new(0, 0, bottom - 1.05))
	tool.Activated:Connect(function()
		onSwing(player, tool)
	end)
	tool.AncestryChanged:Connect(function()
		if tool.Parent == nil then
			swinging[tool] = nil
		end
	end)
	return tool
end

local function findBroom(player: Player): Tool?
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, child in holder:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute(BROOM_ATTRIBUTE) then
					return child
				end
			end
		end
	end
	return nil
end

-- MessService (docs/23): a walis appears in the hand for one sweep. No BROOM_ATTRIBUTE, so setBroom leaves it alone.
function RobberService.ShowSweep(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local held = character:FindFirstChild("SweepBroom") :: Tool?
	if not held then
		local broom = findBroom(player)
		if broom and broom.Parent == character then
			playSwing(broom)
			return
		end
		local fresh = makeBroom(player)
		fresh.Name = "SweepBroom"
		fresh:SetAttribute(BROOM_ATTRIBUTE, nil)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools()
		end
		fresh.Parent = character
		held = fresh
	end
	local tool = held :: Tool
	playSwing(tool)
	local stamp = os.clock()
	tool:SetAttribute("SweptAt", stamp)
	task.delay(1.2, function()
		if tool:GetAttribute("SweptAt") == stamp then
			tool:Destroy()
		end
	end)
end

-- Gives (or takes away) the broom: wanted on a robber night, or while a robber is at this player's shop (testing at any hour).
local function setBroom(player: Player, wanted: boolean)
	local broom = findBroom(player)
	if wanted and broom == nil then
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack and player.Character then
			makeBroom(player).Parent = backpack
		end
	elseif not wanted and broom then
		broom:Destroy()
	end
end

-- An arrow over the robber that shows through walls, so an owner who is away can find them.
local function addMarker(model: Model)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if head == nil then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "RobberMarker"
	gui.Size = UDim2.fromOffset(46, 46)
	gui.StudsOffset = Vector3.new(0, 5.4, 0) -- above the speech bubble (2.4) and the dizzy stars (1.9)
	gui.AlwaysOnTop = true
	gui.MaxDistance = Robber.MarkerMaxDistance
	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.fromScale(1, 1)
	arrow.BackgroundTransparency = 1
	arrow.Text = "▼"
	arrow.TextScaled = true
	arrow.Font = Enum.Font.GothamBlack
	arrow.TextColor3 = Color3.fromRGB(235, 70, 70)
	arrow.TextStrokeColor3 = Color3.fromRGB(255, 255, 255)
	arrow.TextStrokeTransparency = 0
	arrow.Parent = gui
	gui.Parent = head
end

-- Sends a robber to this owner's shop now. `force` (testing) skips the clock and level checks. Returns the visit or nil + reason.
function RobberService.Spawn(owner: Player, force: boolean?): (Visit?, string?)
	if not Validate.isPlayer(owner) then
		return nil, "badPlayer"
	end
	if visits[owner] then
		return nil, "alreadyHere"
	end
	local plot = PlotService.GetPlot(owner)
	local plotIndex = plot and plotIndexOf(plot)
	if not (plot and plotIndex) then
		return nil, "noPlot"
	end
	if not force and not RobberService.Eligible(EconomyService.GetLevel(owner) or 0, #stealableItems(owner)) then
		return nil, "notEligible"
	end
	local start = pathPoint(plot, "StreetEntry") or pathPoint(plot, "Approach") or pathPoint(plot, "Door")
	if not start then
		return nil, "noMarkers"
	end
	local model, humanoid, sack = buildBody(owner, plotIndex, start)
	if not (model and humanoid) then
		return nil, "noBody"
	end
	local visit: Visit = {
		owner = owner, plot = plot, model = model, humanoid = humanoid, hits = 0, lastHit = -10, shooed = false, fleeing = false,
		speed = Robber.SneakSpeed, stunUntil = 0, stage = "street", mode = "sneak", fleeStarted = false, escapeReady = false,
		sack = sack, timedOut = false,
	}
	visits[owner] = visit
	addMarker(model)
	prepareEscape(visit, pathPoint(plot, "Approach") or pathPoint(plot, "Door") or start)
	setBroom(owner, true) -- the owner always has a broom while their robber is about (also for DevTools robbers in daytime)
	task.spawn(function()
		local ok, err = pcall(runVisit, visit)
		if not ok then
			warn("[RobberService] visit failed:", err)
			visits[owner] = nil
			if model.Parent then
				model:Destroy()
			end
		end
	end)
	log.info("a robber heads for", owner.Name, "'s", plot.Name)
	return visit, nil
end

-- ===== The nights =====

local function planNight(nightId: number)
	local eligible = {}
	for _, player in Players:GetPlayers() do
		if visits[player] == nil and PlotService.GetPlot(player) then
			local level = EconomyService.GetLevel(player) or 0
			if RobberService.Eligible(level, #stealableItems(player)) then
				table.insert(eligible, player)
			end
		end
	end
	local rng = Random.new()
	for i = #eligible, 2, -1 do -- shuffle: a different few shops each time
		local j = rng:NextInteger(1, i)
		eligible[i], eligible[j] = eligible[j], eligible[i]
	end
	local count = math.min(rng:NextInteger(Robber.RobbersPerNight[1], Robber.RobbersPerNight[2]), #eligible)
	log.info(`night {nightId}: {count} robber(s) of {#eligible} eligible shop(s)`)
	for i = 1, count do
		local owner = eligible[i]
		task.delay(rng:NextNumber(Robber.StartDelay[1], Robber.StartDelay[2]), function()
			if not Hours.shopOpen() then -- still night, owner still here
				RobberService.Spawn(owner)
			end
		end)
	end
end

local function sweep()
	local nightId = RobberService.NightId(Hours.now(), Hours.dayAt(Workspace:GetServerTimeNow()))
	if nightId and nightId ~= lastPlannedNight then
		lastPlannedNight = nightId
		if RobberService.IsRobberNight(nightId) then
			planNight(nightId)
		end
	end
	for _, player in Players:GetPlayers() do
		setBroom(player, visits[player] ~= nil) -- only while a robber is at THEIR shop (Sean 2026-11-29: not the whole night)
		returnExpired(player)
	end
end

-- ===== The Tanod post (reclaim) =====

-- Why nothing is waiting: the last way an item came back (in the last RECENT_SECONDS), or nothing of theirs is missing.
-- After a rejoin or a server restart the memory is empty, and "nothing missing" is still true (the item is normal again).
local function nothingWaiting(player: Player)
	local list = recentBack[player]
	local last = list and list[#list]
	if last and os.clock() - last.at <= RECENT_SECONDS then
		local why = if last.how == "free" then "already came back to your inventory for free"
			elseif last.how == "bonk" then "is back in your inventory (you bonked it back with the broom)"
			else "is back in your inventory (you claimed it)"
		notify(player, `Nothing waiting for you here: your {last.name} {why}.`)
	else
		notify(player, "Nothing waiting for you here: nothing of yours is missing. Anything a sneaky visitor took is back in your inventory.")
	end
end

-- One press claims every waiting item the player can afford (soonest to come back first) and lists what is left (Ace 2026-12-11).
local function claim(player: Player)
	local now = os.clock()
	if now - (lastClaim[player] or 0) < CLAIM_COOLDOWN then
		return -- a double tap: the first tap already answered
	end
	lastClaim[player] = now
	returnExpired(player) -- an item whose window just ran out is handed back (free) before anything is charged
	local list = StolenItems.List(player)
	if #list == 0 then
		nothingWaiting(player)
		return
	end
	local claimed, paid, left = {}, 0, {}
	for _, entry in list do
		local name = itemName(entry.itemId)
		if not InventoryService.Get(player, entry.uid) then
			StolenItems.Remove(player, entry.uid) -- the item is gone from the inventory some other way
			notify(player, `Your {name} is no longer in your inventory, so there was nothing to claim for it.`, "Problem")
			log.warn(player.Name, "claim: stolen item missing from inventory:", entry.itemId)
		elseif not EconomyService.CanAfford(player, entry.fee) then
			table.insert(left, entry)
		elseif not EconomyService.Spend(player, entry.fee, "TanodFee") then
			notify(player, `The Tanod couldn't take the fee for your {name} just now, so no money was taken. Try again in a moment.`, "Problem")
			log.warn(player.Name, "claim: Spend failed for", entry.itemId, entry.fee)
			table.insert(left, entry)
		else
			StolenItems.Remove(player, entry.uid) -- charged exactly once: the entry is gone the moment the money is taken
			rememberBack(player, name, "claimed")
			table.insert(claimed, `{name} (${entry.fee})`)
			paid += entry.fee
			log.info(player.Name, "reclaimed", entry.itemId, "for", entry.fee)
		end
	end
	if #claimed > 0 then
		local total = if #claimed > 1 then " for $" .. paid else ""
		notify(player, `✅ You got back your {table.concat(claimed, ", ")}{total}. Thank you, Tanod!`, "Good")
	end
	if #left > 0 then
		local lines = {}
		for _, entry in left do
			table.insert(lines, `{itemName(entry.itemId)} (${entry.fee}, free in {clock(entry.secondsLeft)})`)
		end
		local cash = DataService.GetValue(player, "cash")
		local have = if type(cash) == "number" then ` You have ${cash}.` else ""
		notify(player, `The Tanod still keeps your {table.concat(lines, ", ")}.{have} Claim it when you can pay, or wait and it comes back for free.`)
	end
end

local function buildPost()
	local config = Robber.Post
	local post = Workspace:FindFirstChild(config.Name)
	if post == nil then
		post = Instance.new("Part")
		post.Name = config.Name
		post.Size = Vector3.new(4, 6, 2)
		post.Anchored = true
		post.CanCollide = false
		post.Color = Color3.fromRGB(70, 110, 170)
		post.Transparency = if config.Hidden then 1 else 0 -- hidden: the Depot ticket booth is the post
		post.CanQuery = not config.Hidden
		post.Material = Enum.Material.SmoothPlastic
		post.Position = config.Position
		post.Parent = Workspace
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(190, 34)
		gui.StudsOffset = Vector3.new(0, 4.5, 0)
		gui.MaxDistance = 80
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(255, 250, 238)
		label.TextColor3 = Color3.fromRGB(40, 70, 120)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Text = config.Label
		label.Parent = gui
		gui.Parent = post
	end
	local prompt = post:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
	-- One prompt for everyone, so it can't show a player's own fee: the escape message and the claim reply give the fee and time.
	prompt.ActionText = "Claim lost items"
	prompt.ObjectText = "Tanod: small fee, or wait for free"
	prompt.HoldDuration = 0 -- a phone tap claims (Ace 2026-12-11: the 0.4 s hold made a quick tap do nothing)
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	prompt.Triggered:Connect(claim)
end

-- ===== Lifecycle =====

function RobberService.Init(services)
	DataService = services.DataService
	InventoryService = services.InventoryService
	DisplayService = services.DisplayService
	EconomyService = services.EconomyService
	PlotService = services.PlotService
	HoursService = services.HoursService
	CustomerNpcService = services.CustomerNpcService
	log.info("Init")
end

function RobberService.Start()
	folder = Instance.new("Folder")
	folder.Name = "Robbers"
	folder.Parent = Workspace
	buildPost()
	Players.PlayerRemoving:Connect(function(player)
		local visit = visits[player]
		if visit and visit.model.Parent then
			visit.model:Destroy()
		end
		visits[player] = nil
		lastSwing[player] = nil
		lastHint[player] = nil
		recentBack[player] = nil
		lastClaim[player] = nil
		StolenItems.Clear(player)
	end)
	task.spawn(function()
		while true do
			task.wait(PLAN_EVERY)
			local ok, err = pcall(sweep)
			if not ok then
				warn("[RobberService] sweep failed:", err)
			end
		end
	end)
	log.info(`Start: robbers every {Robber.EveryNthNight} nights, Tanod post at {Robber.Post.Position}`)
end

RobberService._makeBroom = makeBroom -- Tests/RobberCheck builds one to check its parts

-- Testing: RobberService.DebugSpawn(player) sends one robber now, whatever the time or level.
function RobberService.DebugSpawn(player: Player)
	return RobberService.Spawn(player, true)
end

-- Testing: one bonk on this player's robber, as if the broom had swung (same range / cooldown rules). Returns "hit" / "far" / nil.
function RobberService.DebugBonk(player: Player): string?
	local visit = visits[player]
	return if visit then hitRobber(visit, player) else nil
end

return RobberService
