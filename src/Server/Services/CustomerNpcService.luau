-- CustomerNpcService.luau (ServerScriptService.Server.Services.CustomerNpcService)
-- Purpose: the BODIES of customers: spawn the model for each customer CustomerService lets in, walk it
-- Door -> Browse -> chosen shelf -> counter queue -> Exit, run the Checkout prompt (owner only, +10%) and the
-- auto checkout. All decisions (who comes, what they buy, the price) stay in CustomerService.
-- Town life (Dev 3, 2026-11-24): if the plot has CustomerPath.StreetEntry + Approach, the customer fades in out on the
-- street, walks StreetEntry -> Approach -> Door, and on leaving walks back out the same way and fades away (no popping
-- in at the door). Plots without them still start at the Door.
-- Owner: Dev 3 (Sean) (agreed with Ace: he owns CustomerService's rules, this file only reacts to it).
-- Depends on: CustomerService (SetSpawnHandler/SetRemovedHandler, ChooseItem, Checkout), PlotService.GetPlot,
-- ServerStorage.NPCs.<CustomerType>, plot CustomerPath.{StreetEntry?,Approach?,Door,Browse1..N,CounterSpot,Exit}, DisplaySlots/Slot<N>,
-- Counter.CheckoutPrompt, Shared.Config.Economy (QueuePatienceSeconds, Think*), Shared.Config.Customers (walkSpeed),
-- walk/idle animations from the model's Animate folder (Roblox defaults if missing).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")

local Log = require(script.Parent.Parent.Lib.Log)
local AccessGroups = require(script.Parent.Parent.Lib.AccessGroups) -- customers walk through players
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Customers = require(ReplicatedStorage.Shared.Config.Customers)
local Reviews = require(ReplicatedStorage.Shared.Config.CustomerReviews)
local Haggling = require(ReplicatedStorage.Shared.Config.CustomerHaggling)
local Patience = require(ReplicatedStorage.Shared.Config.CustomerPatience)
local Lines = require(ReplicatedStorage.Shared.Config.CustomerLines)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local RARE = { Legendary = true, Relic = true, Mythic = true, Secret = true } -- these make shoppers clap (docs/23)
local ChristmasUi = require(ReplicatedStorage.Shared.ChristmasUi)

local CustomerNpcService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("CustomerNpcService", DEBUG)

local CustomerService, PlotService, InventoryService = nil, nil, nil
local CashierService = nil -- Ace: the till (counter tap opens it; auto-checkout waits while it's open)
local MessService = nil
local NpcOutfitService = nil

local WALK_TIMEOUT = 6 -- seconds per waypoint
local CUSTOMER_GROUP = "Customers"
local WALK_ATTEMPTS = 2 -- recompute once from the rig's current position
local BROWSE_PAUSE = 1.5 -- looks around at each browse point
local SHELF_PAUSE = 2 -- looks at the item it picked
local QUEUE_GAP = 2.5 -- studs between customers waiting at the counter
local SIT_FALLBACK = "rbxassetid://2506281703" -- Roblox default R15 sit, used if a model has no Animate.sit
local SIT_LIFT = 0.45 -- studs: root centre above (seat top + half the root's height) while sitting; what a real Roblox Seat
-- does for our Kid / Teen / Grandpa rigs (measured in a playtest 2026-11-29: 0.41-0.49)
local SIT_BACK = 0 -- studs: + = further back into the seat
local LIFT = Vector3.new(0, 3, 0) -- path markers sit on the floor; a placed model stands above them
local FADE_TIME = 0.6 -- customers fade in/out on the street instead of popping
local IDLE_FALLBACK = "rbxassetid://507766388" -- Roblox default R15 idle, used if a model has no Animate.idle
local WALK_FALLBACK = "rbxassetid://913402848" -- Roblox default R15 walk
local WALK_ANIM_SPEED = 16 -- the walk animation matches a WalkSpeed of 16; slower NPCs step slower so feet do not skate

type HaggleQuote = { regular: number, offered: number, uid: string }

type ReviewContext = { typeId: string, finalCashierMood: string? }
type ReviewEntry = { visitId: string, typeId: string, reason: string, mood: string, tone: string, text: string }

type Npc = {
	id: string,
	player: Player,
	typeId: string,
	model: Model,
	humanoid: Humanoid,
	gone: boolean, -- CustomerService removed it (paid, left, timeout...): stop the visit, walk out
	leaving: boolean, -- the walk out has started (only once)
	customerFolder: Folder,
	tillSampleAt: number?,
	beingServed: boolean?,
	waitedForService: number?,
	patienceStage: string?,
	patienceExpired: boolean?,
	atCounter: boolean, -- front of the queue and standing at the counter: Checkout prompt is on
	haggle: number?, -- the discount (fraction) this customer asks for at the till, if it haggles
	haggleQuote: HaggleQuote?,
	haggleOpen: boolean?, -- asked, waiting for the owner's Accept / Decline: the Checkout prompt is replaced by those two
	claim: Vector3?, -- the spot this customer is walking to / standing at in the shop, so nobody else picks the same one (claimSpot)
	chair: BasePart?, -- the outside chair this customer claimed (or sits on)
	seated: boolean?, -- sitting on the waiting bench (root anchored, sit animation playing): standUp before any walk
	standY: number?, -- root height when it sat down, to stand back up at
	sitTrack: AnimationTrack?,
	browsing: boolean?, -- standing still looking at a shelf: another shopper may chat with them
	chattedAt: number?,
}

local npcs: { [string]: Npc } = {} -- [customerId] = Npc
local queues: { [Player]: { string } } = {} -- [owner] = customer ids heading to / waiting at the counter, front first
local folder: Folder? = nil

-- ===== Helpers =====

local function pathPoint(plot: Instance, name: string): Vector3?
	local path = plot:FindFirstChild("CustomerPath")
	local part = path and path:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part.Position else nil
end

local function browsePoints(plot: Instance): { Vector3 }
	local points = {}
	local path = plot:FindFirstChild("CustomerPath")
	for i = 1, 20 do
		local part = path and path:FindFirstChild("Browse" .. i)
		if part and part:IsA("BasePart") then
			table.insert(points, part.Position)
		end
	end
	return points
end

-- Where to stand to look at a shelf slot: the aisle line through the browse points, level with the slot.
local function standPointForSlot(plot: Instance, slotIndex: number): Vector3?
	local slots = plot:FindFirstChild("DisplaySlots")
	local slot = slots and slots:FindFirstChild("Slot" .. slotIndex)
	if not (slot and slot:IsA("BasePart")) then
		return nil
	end
	-- the slot belongs to a shelf piece: stand at that shelf's StandSpot, wherever edit mode put it
	local shelfId = slot:GetAttribute("Piece")
	local shelf = plot:FindFirstChild("Shelves") and plot.Shelves:FindFirstChild(tostring(shelfId))
	local spot = shelf and shelf:FindFirstChild("StandSpot")
	if shelf and shelf:IsA("BasePart") and spot and spot:IsA("Attachment") then
		return Vector3.new(spot.WorldPosition.X, shelf.Position.Y - shelf.Size.Y / 2, spot.WorldPosition.Z)
	end
	local points = browsePoints(plot)
	if #points == 0 then
		return nil
	end
	local a, b = points[1], points[#points]
	local line = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if line.Magnitude < 0.1 then
		return Vector3.new(a.X, a.Y, slot.Position.Z)
	end
	local dir = line.Unit
	local along = (Vector3.new(slot.Position.X, a.Y, slot.Position.Z) - a):Dot(dir)
	return a + dir * along
end

-- Queue spot N (1 = at the counter), stepping back away from the counter.
local function queuePoint(plot: Instance, index: number): Vector3?
	local spot = pathPoint(plot, "CounterSpot")
	local counter = plot:FindFirstChild("Counter")
	if spot == nil then
		return nil
	end
	local back = Vector3.new(0, 0, -1)
	if counter and counter:IsA("BasePart") then
		local away = Vector3.new(spot.X - counter.Position.X, 0, spot.Z - counter.Position.Z)
		if away.Magnitude > 0.1 then
			back = away.Unit
		end
	end
	return spot + back * QUEUE_GAP * (index - 1)
end

-- Two customers must not stand on the same spot (WP1): the shelf spots and browse points are single points, so a second customer
-- heading for a spot someone else holds is nudged to a free bit of floor beside it. A nudge is only used where nothing solid is at
-- chest height (not inside a shelf or wall); with no free place nearby the customer just takes the spot anyway.
local SPOT_GAP = 2.2 -- studs between customers standing in the shop
local NUDGES = {
	Vector3.new(SPOT_GAP, 0, 0), Vector3.new(-SPOT_GAP, 0, 0), Vector3.new(0, 0, SPOT_GAP), Vector3.new(0, 0, -SPOT_GAP),
	Vector3.new(SPOT_GAP, 0, SPOT_GAP), Vector3.new(-SPOT_GAP, 0, -SPOT_GAP), Vector3.new(SPOT_GAP, 0, -SPOT_GAP), Vector3.new(-SPOT_GAP, 0, SPOT_GAP),
}
local function spotIsTaken(npc: Npc, candidate: Vector3): boolean
	for _, other in npcs do
		if other ~= npc and other.player == npc.player and other.claim then
			local flat = Vector3.new(other.claim.X - candidate.X, 0, other.claim.Z - candidate.Z)
			if flat.Magnitude < SPOT_GAP - 0.2 then
				return true
			end
		end
	end
	return false
end
local function spotIsOpenFloor(candidate: Vector3): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if folder then { folder } else {}
	for _, part in workspace:GetPartBoundsInRadius(candidate + Vector3.new(0, 3.2, 0), 1.3, params) do
		if part.CanCollide then
			return false
		end
	end
	return true
end
local function claimSpot(npc: Npc, point: Vector3): Vector3
	local choice = point
	if spotIsTaken(npc, point) then
		for _, nudge in NUDGES do
			local candidate = point + nudge
			if not spotIsTaken(npc, candidate) and spotIsOpenFloor(candidate) then
				choice = candidate
				break
			end
		end
	end
	npc.claim = choice
	return choice
end

-- ===== The till line (Sean, 2026-11-29) =====
-- Places 1-2 stand straight behind the till (1 pays, 2 is next, so the till is never left empty while someone walks over).
-- With the Comfy Waiting Bench, places 3 and 4 sit on its seats (PlotService puts WaitingBench.SeatSpot1/2 on it). Everyone
-- else stands in a line that bends sideways along the counter, towards the door's side: the old straight line ran back
-- across the walk from the door to the Showroom stairs and blocked customers going upstairs.
local function benchSeats(plot: Instance): { BasePart }
	local bench = plot:FindFirstChild("WaitingBench")
	local seats = {}
	for i = 1, 2 do
		local seat = bench and bench:FindFirstChild("SeatSpot" .. i)
		if seat and seat:IsA("BasePart") then
			table.insert(seats, seat)
		end
	end
	-- customer 3 takes the seat nearest the line, so the next one to stand up has the shortest walk
	local second = queuePoint(plot, 2)
	if second then
		table.sort(seats, function(a, b)
			return (a.Position - second).Magnitude < (b.Position - second).Magnitude
		end)
	end
	return seats
end

-- ===== Outside chairs (2026-12-02) =====
-- A customer who has stood in the line a while and got fidgety walks out to a chair by the door and sits there; it comes back
-- in when its turn is near (line place 1-2). Chairs are built here from the Door / Approach markers (no Studio work), two per plot,
-- off to each side of the walk so they never block it. Seated customers lose patience at half speed (they are comfy).
local CHAIR_COUNT = 2
local CHAIR_SIDE = 5 -- studs from the door line
local CHAIR_OUT = 5 -- studs out from the door, towards the street
local SIT_PATIENCE_RATE = 0.5
local CHAIR_LINES = { "My feet are killing me...", "I'll wait outside for a bit.", "Phew, let me sit down.", "Hmph, this line..." }

local function outsideChairs(plot: Instance): { BasePart }
	local folder = plot:FindFirstChild("OutsideChairs")
	if folder == nil then
		local door, approach = pathPoint(plot, "Door"), pathPoint(plot, "Approach")
		if door == nil or approach == nil then
			return {}
		end
		local out = Vector3.new(approach.X - door.X, 0, approach.Z - door.Z)
		if out.Magnitude < 0.1 then
			return {}
		end
		out = out.Unit
		local side = Vector3.new(-out.Z, 0, out.X)
		folder = Instance.new("Folder")
		folder.Name = "OutsideChairs"
		for i = 1, CHAIR_COUNT do
			local sign = if i == 1 then 1 else -1
			local base = door + out * CHAIR_OUT + side * CHAIR_SIDE * sign
			-- stand on the real ground (the door sits on a step, the street is lower): ray down, skipping people
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local skip = { folder }
			for _, plr in Players:GetPlayers() do
				if plr.Character then
					table.insert(skip, plr.Character)
				end
			end
			for _, d in plot:GetDescendants() do
				if d:IsA("Humanoid") and d.Parent then
					table.insert(skip, d.Parent)
				end
			end
			rp.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(base + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), rp)
			base = Vector3.new(base.X, if hit then hit.Position.Y else approach.Y, base.Z)
			local facing = -side * sign -- looks across the walk, at the door line
			local cf = CFrame.lookAt(base, base + facing)
			local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
				local p = Instance.new("Part")
				p.Name, p.Size, p.Color, p.Material = name, size, color, material
				p.Anchored, p.CanCollide = true, true
				p.CFrame = cf * offset
				p.Parent = folder
				return p
			end
			local wood, dark = Color3.fromRGB(150, 105, 66), Color3.fromRGB(96, 66, 40)
			piece("Seat" .. i, Vector3.new(2.2, 0.3, 2), CFrame.new(0, 1.4, 0), wood, Enum.Material.Wood)
			piece("Back" .. i, Vector3.new(2.2, 1.7, 0.3), CFrame.new(0, 2.4, 0.85), wood, Enum.Material.Wood)
			for _, lx in { -0.9, 0.9 } do
				for _, lz in { -0.8, 0.8 } do
					piece("Leg", Vector3.new(0.25, 1.25, 0.25), CFrame.new(lx, 0.62, lz), dark, Enum.Material.Wood)
				end
			end
			local marker = Instance.new("Part") -- the seat top, like the bench's SeatSpot
			marker.Name = "SeatSpot" .. i
			marker.Size = Vector3.new(0.4, 0.1, 0.4)
			marker.Transparency = 1
			marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true, false, false, false
			marker.CFrame = cf * CFrame.new(0, 1.55, 0)
			marker.Parent = folder
		end
		folder.Parent = plot
	end
	local list = {}
	for _, d in folder:GetChildren() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 8) == "SeatSpot" then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a, b) return a.Name < b.Name end)
	return list
end

-- The first outside chair nobody has claimed (claims live on the part's attribute, cleared when the customer leaves it).
local function freeChair(plot: Instance, forNpc: any): BasePart?
	for _, seat in outsideChairs(plot) do
		local by = seat:GetAttribute("ClaimedBy")
		-- a claim by a customer who has since left (any exit path) counts as free
		if by == nil or by == forNpc.id or CustomerService.GetCustomers(forNpc.player)[by] == nil then
			return seat
		end
	end
	return nil
end

local function releaseChair(npc: any)
	local seat = npc.chair
	npc.chair = nil
	if seat and seat.Parent and seat:GetAttribute("ClaimedBy") == npc.id then
		seat:SetAttribute("ClaimedBy", nil)
	end
end

-- Where line place `index` is: a floor point to walk to, plus the seat to sit on there (nil = stand).
local function linePlace(plot: Instance, index: number): (Vector3?, BasePart?)
	local first, second = queuePoint(plot, 1), queuePoint(plot, 2)
	if index <= 2 or first == nil or second == nil then
		return queuePoint(plot, index), nil
	end
	local seats = benchSeats(plot)
	local seat = seats[index - 2]
	if seat then
		local front = seat.CFrame * Vector3.new(0, 0, -1.8) -- just in front of the seat, on the floor
		return Vector3.new(front.X, first.Y, front.Z), seat
	end
	local back = second - first
	local side = Vector3.new(-back.Z, 0, back.X).Unit
	local door = pathPoint(plot, "Door")
	if door and (door - second):Dot(side) < 0 then
		side = -side
	end
	local spot = second + side * QUEUE_GAP * (index - 2 - #seats)
	if spotIsOpenFloor(spot) then
		return spot, nil
	end
	return queuePoint(plot, index), nil -- something stands there (a shelf moved in edit mode): the old straight line
end

-- Sitting is done by hand (anchor + sit animation), not with a Roblox Seat: a Seat grabs anyone who touches it, so players
-- walking past would sit down and take the customers' places.
local function sitDown(npc: Npc, seat: BasePart)
	local root = npc.model.PrimaryPart
	if npc.gone or npc.seated or root == nil or npc.model.Parent == nil then
		return
	end
	npc.seated = true
	npc.standY = root.Position.Y
	root.Anchored = true
	npc.model:PivotTo(seat.CFrame * CFrame.new(0, root.Size.Y / 2 + SIT_LIFT, SIT_BACK))
	if npc.sitTrack == nil then
		local animator = npc.humanoid:FindFirstChildOfClass("Animator")
		if animator then
			local ok, track = pcall(function()
				-- the model's own Animate.sit if an artist put one there, else Roblox's default R15 sit
				local animate = npc.model:FindFirstChild("Animate")
				local holder = animate and animate:FindFirstChild("sit")
				local animation = holder and holder:FindFirstChildWhichIsA("Animation")
				if animation == nil then
					animation = Instance.new("Animation")
					animation.AnimationId = SIT_FALLBACK
				end
				return animator:LoadAnimation(animation)
			end)
			if ok then
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Action -- over the idle
				npc.sitTrack = track
			end
		end
	end
	if npc.sitTrack then
		npc.sitTrack:Play(0.2)
	end
	npc.model:SetAttribute("Seated", true)
	log.info(npc.id, "sits on the waiting bench")
end

local function standUp(npc: Npc)
	if not npc.seated then
		return
	end
	npc.seated = false
	npc.model:SetAttribute("Seated", nil)
	if npc.sitTrack then
		npc.sitTrack:Stop(0.2)
	end
	local root = npc.model.PrimaryPart
	if root then
		-- step off forward (clear of the bench) at standing height, then let the humanoid walk again
		local front = root.CFrame * CFrame.new(0, 0, -1.8)
		local y = npc.standY or front.Position.Y
		npc.model:PivotTo(CFrame.new(Vector3.new(front.Position.X, y, front.Position.Z)) * front.Rotation)
		root.Anchored = false
	end
end

-- One straight MoveTo with a timeout. Returns reached, cancelled.
local function moveStep(npc: Npc, target: Vector3, isExit: boolean?): (boolean, boolean)
	local humanoid = npc.humanoid
	if npc.gone and not isExit then
		return false, true
	end
	if humanoid.Parent == nil or humanoid.Health <= 0 then
		return false, false
	end
	local finished, success = false, false
	local connection = humanoid.MoveToFinished:Connect(function(ok)
		finished, success = true, ok
	end)
	humanoid:MoveTo(target)
	local started = os.clock()
	while not finished and os.clock() - started < WALK_TIMEOUT do
		if npc.gone and not isExit then
			break
		end
		task.wait(0.1)
	end
	connection:Disconnect()
	return finished and success, npc.gone and not isExit
end

-- Walks around furniture with the Roblox pathfinder (shelves can stand anywhere since edit mode, upstairs too). Returns
-- "reached", "cancelled" or "failed" (no path / blocked).
local function followPath(npc: Npc, target: Vector3, isExit: boolean?): string
	local root = npc.model.PrimaryPart
	if npc.gone and not isExit then
		return "cancelled"
	end
	if root == nil or npc.humanoid.Parent == nil or npc.humanoid.Health <= 0 then
		return "failed"
	end
	-- Costs: the delivery corner's invisible PathfindingModifier (PlotService.applyDeliveryArea) is never walked through
	local path = PathfindingService:CreatePath({
		AgentRadius = 1.8, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6,
		Costs = { DeliveryArea = math.huge },
	})
	local ok = pcall(function()
		path:ComputeAsync(root.Position, target)
	end)
	if npc.gone and not isExit then
		return "cancelled"
	end
	if not ok or path.Status ~= Enum.PathStatus.Success then
		log.info(npc.id, "no path", if ok then path.Status.Name else "error", "from", root.Position, "to", target)
		return "failed"
	end
	local waypoints = path:GetWaypoints()
	if #waypoints < 2 then
		-- A degenerate path only counts if the rig is already at the marker.
		local delta = root.Position - target
		return if Vector2.new(delta.X, delta.Z).Magnitude <= 1 and math.abs(delta.Y - LIFT.Y) <= 2
			then "reached" else "failed"
	end
	for i = 2, #waypoints do
		local reached, cancelled = moveStep(npc, waypoints[i].Position, isExit)
		if cancelled then
			return "cancelled"
		end
		if not reached then
			log.info(npc.id, "step not reached: at", root.Position, "wanted", waypoints[i].Position, "final", target)
			return "failed"
		end
	end
	return "reached"
end

-- The Roblox pathfinder often finds no path over the Showroom's long staircase as a whole (stair foot -> upstairs fails) although
-- every piece works (door -> top step, top step -> upstairs). So when a direct path to the OTHER floor fails, walk it in legs:
-- to the stair foot, up (or down) the stairs, then on to the target (Sean, 2026-11-28: the upstairs shelves need it).
local FLOOR_CHANGE = 8 -- studs of height that mean "the other floor"
local STAIR_STEP_OFF = 3 -- studs to walk straight off the stairs onto the floor before planning the last leg
local function stairEnds(npc: Npc): (Vector3?, Vector3?)
	local plot = PlotService.GetPlot(npc.player)
	local room = plot and plot:FindFirstChild("Expansion_Showroom")
	local stairs = room and room:FindFirstChild("Stairs", true)
	if stairs == nil then
		return nil, nil
	end
	local bottom, top = nil, nil
	for _, step in stairs:GetChildren() do
		if step:IsA("BasePart") and string.match(step.Name, "^Step%d+$") then
			local surface = step.Position + Vector3.new(0, step.Size.Y / 2 + 0.1, 0)
			if bottom == nil or surface.Y < bottom.Y then
				bottom = surface
			end
			if top == nil or surface.Y > top.Y then
				top = surface
			end
		end
	end
	return bottom, top
end

local function followPathViaStairs(npc: Npc, target: Vector3, isExit: boolean?): string
	local result = followPath(npc, target, isExit)
	local root = npc.model.PrimaryPart
	if result ~= "failed" or root == nil or math.abs(target.Y - root.Position.Y) < FLOOR_CHANGE then
		return result
	end
	local bottom, top = stairEnds(npc)
	if bottom == nil or top == nil then
		return result
	end
	local goingUp = target.Y > root.Position.Y
	-- the stairs leg ends ON the last step's edge, where the pathfinder finds no path onwards (NoPath from the top step to every
	-- upstairs shelf, Sean 2026-12-05), so step straight off the stairs onto the floor before the last leg
	local along = Vector3.new(top.X - bottom.X, 0, top.Z - bottom.Z)
	local off = if along.Magnitude > 0.1 then along.Unit * STAIR_STEP_OFF else Vector3.zero
	local landing = if goingUp then top + off else bottom - off
	for i, leg in { if goingUp then bottom else top, if goingUp then top else bottom, target } do
		local legResult = followPath(npc, leg, isExit)
		if legResult ~= "reached" then
			return legResult
		end
		if i == 2 then
			local _, cancelled = moveStep(npc, landing, isExit)
			if cancelled then
				return "cancelled"
			end
		end
	end
	return "reached"
end

-- A blocked visit leaves through CustomerService and releases its reservation.
-- A blocked exit ends in place because its customer record is already gone.
-- optional = a habit detour: if it cannot be reached the customer carries on instead of leaving the shop
local function walkTo(npc: Npc, target: Vector3, isExit: boolean?, attemptPath, optional: boolean?): boolean
	local route = attemptPath or followPathViaStairs
	for _ = 1, WALK_ATTEMPTS do
		if npc.gone and not isExit then
			return false
		end
		local result = route(npc, target, isExit)
		if (npc.gone and not isExit) or result == "cancelled" then
			return false
		end
		if result == "reached" then
			return true
		end
	end
	log.info(npc.id, "route blocked after", WALK_ATTEMPTS, "attempts", if isExit then "(exit)" else "(visit)")
	if not isExit and not optional then
		CustomerService.Leave(npc.player, npc.id, "pathBlocked")
	end
	return false
end

local function waitWhileHere(npc: Npc, seconds: number): boolean
	local untilTime = os.clock() + seconds
	while os.clock() < untilTime do
		if npc.gone then
			return false
		end
		task.wait(0.1)
	end
	return true
end

-- ===== Checkout prompt (one per plot, on the counter) =====

local function joinQueue(npc: Npc)
	queues[npc.player] = queues[npc.player] or {}
	table.insert(queues[npc.player], npc.id)
end

local function queueIndex(npc: Npc): number?
	return table.find(queues[npc.player] or {}, npc.id)
end

local function frontNpc(player: Player): Npc?
	local queue = queues[player]
	local id = queue and queue[1]
	return id and npcs[id] or nil
end

local resolveHaggle: (Player, Npc, HaggleQuote, boolean, Random?) -> boolean

local function quoteHaggle(npc: Npc): HaggleQuote?
	local record = CustomerService.GetCustomers(npc.player)[npc.id]
	local item = record and record.uid and InventoryService and InventoryService.Get(npc.player, record.uid)
	if not item or type(item.stars) ~= "number" or not npc.haggle then
		return nil
	end
	local regular = InventoryService.SalePrice(npc.player, item, record.wishMatched)
	if regular <= 0 then
		return nil
	end
	return { regular = regular, offered = math.max(1, math.floor(regular * (1 - npc.haggle) + 0.5)), uid = record.uid }
end

local function clearHaggle(npc: Npc)
	if npc.haggleOpen or npc.haggleQuote then
		npc.haggleOpen = false
		npc.haggleQuote = nil
		npc.model:SetAttribute("HaggleQuote", nil)
	end
end

local function refreshPrompt(player: Player)
	local plot = PlotService.GetPlot(player)
	local counter = plot and plot:FindFirstChild("Counter")
	local prompt = counter and counter:FindFirstChild("CheckoutPrompt")
	if not (counter and prompt and prompt:IsA("ProximityPrompt")) then
		return
	end
	local front = frontNpc(player)
	local ready = front ~= nil and front.atCounter and not front.gone
	local quote = if ready and front and front.haggleOpen then front.haggleQuote else nil
	prompt.Enabled = ready and not quote
	prompt.ActionText = "Checkout"
	prompt.ObjectText = if front then front.typeId else ""
	for _, spec in {
		{ "HaggleYes", "Accept", Enum.KeyCode.F, Enum.KeyCode.ButtonX, -80, true },
		{ "HaggleNo", "Decline", Enum.KeyCode.G, Enum.KeyCode.ButtonY, 80, false },
	} do
		local previous = counter:FindFirstChild(spec[1])
		-- Keep the prompt that is already showing this very offer: it is rebuilt on every queue change, and with a crowd that
		-- happened mid-click, so Accept / Decline "did nothing" (2026-12-02).
		local keep = previous ~= nil and front ~= nil and quote ~= nil and previous:GetAttribute("QuoteUid") == quote.uid
			and previous:GetAttribute("FrontId") == front.id
		if previous and not keep then
			previous:Destroy()
		end
		if front and quote and not keep then
			-- Bind each native prompt to the offer it showed. A queued old input cannot answer a successor.
			local answer = prompt:Clone()
			answer.Name = spec[1]
			answer.ActionText = if spec[6] then string.format("Accept $%d", quote.offered) else "Decline"
			answer.KeyboardKeyCode = spec[3]
			answer.GamepadKeyCode = spec[4]
			answer.UIOffset = Vector2.new(spec[5], 0)
			answer.Enabled = true
			answer:SetAttribute("OwnerUserId", player.UserId)
			answer:SetAttribute("QuoteUid", quote.uid)
			answer:SetAttribute("FrontId", front.id)
			answer.Triggered:Connect(function(tapper: Player)
				if plot:GetAttribute("OwnerUserId") == tapper.UserId then
					resolveHaggle(tapper, front, quote, spec[6], nil)
				end
			end)
			answer.Parent = counter
		end
	end
end

local function removeFromQueue(npc: Npc)
	local queue = queues[npc.player]
	local index = queue and table.find(queue, npc.id)
	if index then
		table.remove(queue, index)
	end
	npc.atCounter = false
end

local function openTill(npc: Npc)
	if not CashierService.IsOpenFor(npc.player, npc.id) then
		CashierService.Open(npc.player, npc.id, function(openedAt: number)
			if not CustomerNpcService._tickTill(npc, openedAt) then
				return false
			end
			-- _tickTill settled waiting exactly to the cashier's opening timestamp.
			npc.beingServed = true
			return true
		end)
	end
end

local function hookCheckoutPrompt(plot: Instance)
	local counter = plot:FindFirstChild("Counter")
	local prompt = counter and counter:FindFirstChild("CheckoutPrompt")
	if not (prompt and prompt:IsA("ProximityPrompt")) then
		log.warn(plot.Name, "has no Counter.CheckoutPrompt")
		return
	end
	prompt.Enabled = false
	-- Haggling: the Accept / Decline prompts are built per offer by refreshPrompt (bound to that quote), not here.
	-- (2026-12-03 fix: an older forward declaration of resolveHaggle here shadowed the real one, so the per-offer
	-- prompts called nil, the haggle never ended and the Checkout prompt never came back.)
	prompt.Triggered:Connect(function(tapper: Player)
		-- Only the shop owner can check out their own customers; visitors' taps are ignored.
		if plot:GetAttribute("OwnerUserId") ~= tapper.UserId then
			return
		end
		local front = frontNpc(tapper)
		if front == nil or not front.atCounter or front.gone or front.haggleOpen then
			return
		end
		if not CustomerNpcService._tickTill(front, os.clock()) then
			return
		end
		-- Cashier (Ace): open the till; the sale happens when the owner gives the right change (CashierService).
		-- Without the CashierService the old instant checkout still works.
		if CashierService then
			openTill(front)
			return
		end
		if not CustomerNpcService._tickTill(front, os.clock()) then
			return
		end
		front.atCounter = false
		refreshPrompt(tapper)
		local ok, reason, result = CustomerService.Checkout(tapper, front.id, true)
		log.info(`{tapper.Name} checked out {front.id}:`, ok, reason or "", result and result.total or "")
	end)
end

-- ===== One visit =====

-- Fades the whole body in (visible = true) or out. Each part remembers its own look (BaseTransparency) so glasses,
-- hair and the invisible root part come back exactly as they were. The server's tween replicates to everyone.
local function fade(model: Model, visible: boolean)
	for _, d in model:GetDescendants() do
		if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
			local base = d:GetAttribute("BaseTransparency")
			if base == nil then
				base = d.Transparency
				d:SetAttribute("BaseTransparency", base)
			end
			if visible then
				d.Transparency = 1
			end
			TweenService:Create(d, TweenInfo.new(FADE_TIME), { Transparency = if visible then base else 1 }):Play()
		end
	end
end

local function walkOut(npc: Npc, fadeInPlace: boolean?)
	if npc.leaving then
		return
	end
	npc.leaving = true
	standUp(npc) -- a customer giving up on the bench gets up first
	npc.claim = nil -- the spot is free for the next customer
	removeFromQueue(npc)
	refreshPrompt(npc.player)
	local plot = PlotService.GetPlot(npc.player)
	local exit = plot and pathPoint(plot, "Exit")
	if not fadeInPlace and exit and npc.model.Parent then
		fadeInPlace = not walkTo(npc, exit, true)
	end
	-- An unreachable leg ends the walk instead of skipping to a later marker.
	local approach = plot and pathPoint(plot, "Approach")
	local street = plot and pathPoint(plot, "StreetEntry")
	if not fadeInPlace and approach and street and npc.model.Parent then
		if walkTo(npc, approach, true) then
			walkTo(npc, street, true)
		end
		fadeInPlace = true
	end
	if fadeInPlace and npc.model.Parent then
		local root = npc.model.PrimaryPart
		if root and npc.humanoid.Parent then
			npc.humanoid:MoveTo(root.Position)
		end
		fade(npc.model, false)
		task.wait(FADE_TIME)
	end
	npcs[npc.id] = nil
	if npc.model.Parent then
		npc.model:Destroy()
	end
end

-- Turns the customer smoothly to look at a point (flat), so it never faces the wrong way at a shelf or the till.
local function faceToward(npc: Npc, target: Vector3)
	local root = npc.model.PrimaryPart
	if not (root and npc.model.Parent) then
		return
	end
	local from = root.Position
	local flat = Vector3.new(target.X, from.Y, target.Z)
	if (flat - from).Magnitude < 0.1 then
		return
	end
	TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(from, flat) }):Play()
end

-- A speech bubble line for a moment (the UI shows the "Say" attribute); cleared after `seconds`.
local function say(npc: Npc, group: { string }?, seconds: number?)
	if not (group and #group > 0 and npc.model.Parent) then
		return
	end
	-- Pasko: a friendly greeting in place of some plain look / buy / deal lines (about 1 in 4)
	if (group == Lines.look or group == Lines.buy or group == Lines.deal) and ChristmasUi.IsActive() and math.random() < 0.25 then
		group = Lines.pasko
	end
	local line = group[Random.new():NextInteger(1, #group)]
	npc.model:SetAttribute("Say", line)
	task.delay(seconds or 2.4, function()
		if npc.model.Parent and npc.model:GetAttribute("Say") == line then
			npc.model:SetAttribute("Say", "")
		end
	end)
end

-- ===== Visible habits (Config/Customers.<type>.habit, docs/23 step 2). Looks only: they never change a sale. =====
local function hop(npc: Npc, times: number)
	local root = npc.model.PrimaryPart
	if not (root and root.Anchored) then
		local humanoid = npc.model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Jump = true
		end
		return
	end
	TweenService:Create(root, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, times - 1, true), { CFrame = root.CFrame + Vector3.new(0, 1.2, 0) }):Play()
end

-- at the shelf, before they decide: react to a mess or a very rare item, else their own habit
local function shelfHabit(npc: Npc, itemId: string): boolean
	local habit = Customers[npc.typeId] and Customers[npc.typeId].habit
	local item = Items[itemId]
	if MessService and MessService.Count(npc.player) > 0 then
		say(npc, Lines.mess, 2.2)
	elseif item and RARE[item.rarity] then
		say(npc, Lines.wow, 2.2)
		hop(npc, 2)
	elseif habit == "hop" then
		say(npc, Lines.excited, 2.2)
		hop(npc, 3)
	elseif habit == "phone" then
		say(npc, Lines.phone, 2.2)
	else
		return true
	end
	return waitWhileHere(npc, 2.2)
end

-- a collector looks at downstairs exhibits first (if they cannot get there they just carry on)
local function admireExhibit(npc: Npc, plot: Instance)
	local slots = plot:FindFirstChild("ExhibitSlots")
	local door = pathPoint(plot, "Door")
	local floor = plot:FindFirstChild("Floor")
	if not (slots and door and floor and floor:IsA("BasePart")) then
		return
	end
	local stops = (Customers[npc.typeId] and Customers[npc.typeId].exhibitStops) or 1
	for _, slot in slots:GetChildren() do
		if npc.gone or stops <= 0 then
			return
		end
		if slot:IsA("BasePart") and slot:GetAttribute("ItemId") ~= nil and slot.Position.Y - floor.Position.Y < 10 then
			local toward = Vector3.new(door.X - slot.Position.X, 0, door.Z - slot.Position.Z)
			if toward.Magnitude > 1 then
				local spot = Vector3.new(slot.Position.X, door.Y, slot.Position.Z) + toward.Unit * 4.5
				if walkTo(npc, claimSpot(npc, spot), nil, nil, true) then
					faceToward(npc, slot.Position)
					say(npc, Lines.admire, 2.5)
					waitWhileHere(npc, 2.8)
				end
				stops -= 1
			end
		end
	end
end

-- grandpa sits down for a moment before joining the line (only when nobody is queueing)
local function restOnBench(npc: Npc, plot: Instance)
	local queue = queues[npc.player]
	local seat = benchSeats(plot)[1]
	if (queue and #queue > 0) or not seat then
		return
	end
	if walkTo(npc, Vector3.new(seat.Position.X, seat.Position.Y - 1.55, seat.Position.Z), nil, nil, true) then
		sitDown(npc, seat)
		say(npc, Lines.rest, 2.8)
		waitWhileHere(npc, 4)
		standUp(npc)
	end
end

local function randomIn(range: { number }): number
	return Random.new():NextNumber(range[1], range[2])
end

local function declineChance(typeId: string, discount: number): number
	return math.clamp(discount * (Haggling.DeclineFactorByType[typeId] or Haggling.DefaultDeclineFactor), 0, 1)
end

local function publishHaggle(npc: Npc, quote: HaggleQuote?)
	if not quote then
		clearHaggle(npc)
		return
	end
	npc.haggleQuote = quote
	npc.model:SetAttribute("HaggleQuote", string.format("Regular $%d · Offer $%d", quote.regular, quote.offered))
end

function resolveHaggle(owner: Player, front: Npc, quote: HaggleQuote, accept: boolean, rng: Random?): boolean
	if frontNpc(owner) ~= front or not front.atCounter or not front.haggleOpen or front.haggleQuote ~= quote then
		return false
	end
	if not CustomerNpcService._tickTill(front, os.clock()) then
		return false
	end
	local current = quoteHaggle(front)
	if not current or current.uid ~= quote.uid or current.regular ~= quote.regular or current.offered ~= quote.offered then
		publishHaggle(front, current)
		refreshPrompt(owner)
		return false
	end
	clearHaggle(front)
	local ask = front.haggle or 0
	if accept then
		CustomerService.SetPriceMult(owner, front.id, 1 - ask)
		say(front, Lines.deal, 2.5)
		log.info(front.id, "haggle accepted:", ask)
	elseif (rng or Random.new()):NextNumber() < declineChance(front.typeId, ask) then
		say(front, Lines.refused, 2.5)
		front.atCounter = false
		refreshPrompt(owner)
		log.info(front.id, "haggle declined: the customer left")
		CustomerService.Leave(owner, front.id, "haggled")
		return true
	else
		CustomerService.SetNoTip(owner, front.id)
		say(front, Lines.grumble, 2.5)
		log.info(front.id, "haggle declined: the customer pays full price")
	end
	refreshPrompt(owner)
	return true
end

-- Walk to a few DIFFERENT stocked shelves, turn to the item there and react to it. Rarer items pull harder.
-- Empty shelves are never visited. Returns false if the customer left or got stuck on the way.
local BROWSE_WEIGHT_BY_RARITY = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Relic = 6, Mythic = 6, Secret = 6 }

-- ===== reactions: Roblox's built-in R15 emotes, and a short exchange between two shoppers =====
local EMOTES = { point = "rbxassetid://507770453", cheer = "rbxassetid://507770677" }
local EMOTES_R6 = { point = "rbxassetid://128853357", cheer = "rbxassetid://129423030" }
local CHAT_RANGE, CHAT_COOLDOWN = 8, 30
local chatBusy: { [Player]: number } = {} -- one shared moment per shop at a time

local function emote(npc: Npc, name: string)
	local animator = npc.humanoid:FindFirstChildOfClass("Animator")
	if not animator or npc.seated then
		return
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = (if npc.humanoid.RigType == Enum.HumanoidRigType.R6 then EMOTES_R6 else EMOTES)[name]
	local ok, track = pcall(animator.LoadAnimation, animator, animation)
	if ok then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		track:Play(0.2)
		task.delay(1.8, track.Stop, track, 0.3)
	end
end

local function tryChat(npc: Npc, rng: Random)
	local now = os.clock()
	local root = npc.model.PrimaryPart
	if not root or now < (chatBusy[npc.player] or 0) or now - (npc.chattedAt or -CHAT_COOLDOWN) < CHAT_COOLDOWN then
		return
	end
	for _, other in npcs do
		local otherRoot = other.model.PrimaryPart
		if other ~= npc and other.player == npc.player and other.browsing and not other.gone and otherRoot
			and (otherRoot.Position - root.Position).Magnitude < CHAT_RANGE and rng:NextNumber() < 0.6 then
			chatBusy[npc.player] = now + 6
			npc.chattedAt, other.chattedAt = now, now
			faceToward(npc, otherRoot.Position)
			say(npc, Lines.remark, 2)
			task.delay(1.6, function()
				if not other.gone and other.browsing then
					faceToward(other, root.Position)
					say(other, Lines.reply, 2)
				end
			end)
			return
		end
	end
end

-- A big sale: shoppers standing nearby in the same shop cheer, one of them says so.
local function cheerSale(buyer: Npc)
	local itemId = buyer.model:GetAttribute("ItemId")
	local item = itemId and Items[itemId]
	if not item or (BROWSE_WEIGHT_BY_RARITY[item.rarity] or 1) < 4 then
		return
	end
	local spoke = false
	for _, other in npcs do
		local root = other.model.PrimaryPart
		if other ~= buyer and other.player == buyer.player and not other.gone and root and root.AssemblyLinearVelocity.Magnitude < 1 then
			emote(other, "cheer")
			if not spoke then
				spoke = true
				say(other, Lines.cheer, 2.4)
			end
		end
	end
end

local function browseDisplays(npc: Npc, plot: Instance, stops: number, pause: number, rng: Random): boolean
	local slots = plot:FindFirstChild("DisplaySlots")
	local seen = {}
	for _, entry in CustomerService.ForSale(npc.player) do
		local part = slots and slots:FindFirstChild("Slot" .. entry.slot)
		local stand = standPointForSlot(plot, entry.slot)
		if part and part:IsA("BasePart") and stand then
			local rarity = Items[entry.itemId] and Items[entry.itemId].rarity
			local category = Items[entry.itemId] and Items[entry.itemId].category
			table.insert(seen, { stand = stand, look = part.Position, rarity = rarity, category = category, weight = BROWSE_WEIGHT_BY_RARITY[rarity] or 1 })
		end
	end
	local favourite = Customers[npc.typeId] and Customers[npc.typeId].prefersCategory
	while stops > 0 and #seen > 0 do
		-- a shelf of their favourite category wins while one is left; then rarity decides as usual
		local function weightOf(spot): number
			if favourite then
				for _, other in seen do
					if other.category == favourite then
						return if spot.category == favourite then spot.weight else 0
					end
				end
			end
			return spot.weight
		end
		local total = 0
		for _, spot in seen do
			total += weightOf(spot)
		end
		local roll, index = rng:NextNumber() * total, 1
		while index < #seen and (weightOf(seen[index]) == 0 or roll > weightOf(seen[index])) do
			roll -= weightOf(seen[index])
			index += 1
		end
		local spot = table.remove(seen, index)
		if not walkTo(npc, claimSpot(npc, spot.stand)) then
			return false
		end
		faceToward(npc, spot.look)
		if RARE[spot.rarity] then
			say(npc, Lines.wow, 2.2)
			emote(npc, "point")
		elseif rng:NextNumber() < 0.7 then -- not every stop: a room where everyone talks nonstop reads as scripted
			say(npc, Lines.inspect, 2)
		end
		npc.browsing = true
		tryChat(npc, rng)
		local stayed = waitWhileHere(npc, pause * (0.8 + rng:NextNumber() * 0.8))
		npc.browsing = false
		if not stayed then
			return false
		end
		stops -= 1
	end
	return true
end

-- Browse the shelves, choose an item and decide (buy / think / pass). Returns true when the customer wants to pay.
local function shopForItem(npc: Npc, plot: Instance, returning: boolean): boolean
	local rng = Random.new()
	local personality = Customers[npc.typeId] or {}
	local browseMult = personality.browseMult or 1
	-- a window shopper looks at more shelves for longer, a kid rushes through
	if not browseDisplays(npc, plot, rng:NextInteger(1, if browseMult > 1.2 then 3 else 2), BROWSE_PAUSE * browseMult, rng) then
		return false
	end
	-- Pick an item (reserves it). nil = nothing to buy: CustomerService removes it, the removed handler walks it out.
	local choice = CustomerService.ChooseItem(npc.player, npc.id)
	if choice == nil then
		return false
	end
	npc.model:SetAttribute("ItemId", choice.itemId)
	local stand = standPointForSlot(plot, choice.slot)
	if stand and not walkTo(npc, claimSpot(npc, stand)) then
		return false
	end
	-- look at the item (turn to the shelf slot), say something, take a moment: never an instant sale
	local slots = plot:FindFirstChild("DisplaySlots")
	local slotPart = slots and slots:FindFirstChild("Slot" .. choice.slot)
	if slotPart and slotPart:IsA("BasePart") then
		faceToward(npc, slotPart.Position)
	end
	if not shelfHabit(npc, choice.itemId) then
		return false
	end
	say(npc, Lines.look, SHELF_PAUSE)
	if not waitWhileHere(npc, SHELF_PAUSE + 1) then
		return false
	end
	local outcome, reason = CustomerService.Judge(npc.player, npc.id, nil, returning)
	if outcome == "buy" then
		say(npc, if returning then Lines.back else Lines.buy, 2)
		waitWhileHere(npc, 1.2)
		if npc.gone then
			return false
		end
		-- some customers will ask for a discount once they get to the till (see Customers.<type>.haggleChance)
		npc.haggle = CustomerService.HaggleOffer(npc.typeId)
		npc.haggleOpen = npc.haggle ~= nil
		return true
	end
	if outcome == "think" then
		-- "let me think about it": puts the item back, wanders off, may come back
		say(npc, Lines.think, 2.6)
		waitWhileHere(npc, 1.4)
		npc.model:SetAttribute("ItemId", nil)
		CustomerService.Reconsider(npc.player, npc.id)
		if not browseDisplays(npc, plot, 1, BROWSE_PAUSE, rng) then
			return false
		end
		if not waitWhileHere(npc, randomIn(Economy.ThinkAwaySeconds)) then
			return false
		end
		if rng:NextNumber() < Economy.ThinkReturnChance then
			return shopForItem(npc, plot, true)
		end
		say(npc, Lines.gone, 2.5)
		waitWhileHere(npc, 1.5)
		CustomerService.Leave(npc.player, npc.id, "passed")
		return false
	end
	local lines = Lines.critique[reason or "notWanted"] or Lines.critique.notWanted
	say(npc, lines, 3)
	waitWhileHere(npc, 2.2)
	CustomerService.Leave(npc.player, npc.id, "passed")
	return false
end

-- One cumulative budget per visit. Call only for completed waiting intervals.
function CustomerNpcService._updatePatience(npc: Npc, seconds: number, waiting: boolean): boolean
	if npc.gone or npc.patienceExpired or not CustomerService.GetCustomers(npc.player)[npc.id] then
		return false
	end
	if npc.model.Parent ~= npc.customerFolder then
		npc.patienceExpired = true
		npc.atCounter = false
		refreshPrompt(npc.player)
		clearHaggle(npc)
		CustomerService.Leave(npc.player, npc.id, "rigMissing")
		return false
	end
	-- the Comfy Waiting Bench upgrade stretches every customer's patience (CustomerService.PatienceMult)
	local limit = (Patience.Seconds[npc.typeId] or Patience.DefaultSeconds) * CustomerService.PatienceMult(npc.player)
	if waiting and CustomerService.OwnerBusy and CustomerService.OwnerBusy(npc.player) then
		waiting = false -- the owner is restoring: no impatience
	end
	local elapsed = (npc.waitedForService or 0) + (if waiting then seconds else 0)
	npc.waitedForService = elapsed
	if elapsed >= limit then
		npc.patienceExpired = true
		npc.atCounter = false
		npc.model:SetAttribute("AtCounter", nil)
		npc.model:SetAttribute("PatienceStage", nil)
		refreshPrompt(npc.player)
		log.info(npc.id, "gave up waiting for service")
		clearHaggle(npc)
		CustomerService.Leave(npc.player, npc.id, "impatient")
		return false
	end
	local stage = if elapsed >= limit * Patience.IrritatedAt then "Irritated"
		elseif elapsed >= limit * Patience.FidgetingAt then "Fidgeting" else "Calm"
	if npc.patienceStage ~= stage then
		npc.patienceStage = stage
		npc.model:SetAttribute("PatienceStage", stage)
	end
	return true
end

-- Charge the old state up to the transition, even when a till opens and closes between polls.
local function settleTill(npc: Npc, now: number)
	local previous = npc.tillSampleAt
	if previous and not npc.beingServed then
		npc.waitedForService = (npc.waitedForService or 0) + (now - previous)
	end
	npc.tillSampleAt = now
end

function CustomerNpcService._tickTill(npc: Npc, now: number): boolean
	if npc.gone or npc.patienceExpired then
		return false
	end
	settleTill(npc, now)
	return CustomerNpcService._updatePatience(npc, 0, false)
end

local function runVisit(npc: Npc, plot: Instance)
	-- Walk in from the street (only if this plot has the street markers).
	local approach = pathPoint(plot, "Approach")
	local door = pathPoint(plot, "Door")
	if pathPoint(plot, "StreetEntry") and approach and door then
		if not walkTo(npc, approach) or not walkTo(npc, door) then
			return
		end
	end

	local habit = Customers[npc.typeId] and Customers[npc.typeId].habit
	if habit == "admire" then
		admireExhibit(npc, plot)
		if npc.gone then
			return
		end
	end

	if not shopForItem(npc, plot, false) or npc.gone then
		return
	end

	if habit == "rest" then
		restOnBench(npc, plot)
		if npc.gone then
			return
		end
	end

	-- Queue at the counter, moving up as the people in front are served.
	joinQueue(npc)
	npc.claim = nil -- off the shelf spot: the queue has its own spacing
	local walkedTo = nil -- the line place this customer last walked to (index + seat), so it only moves when that changes
	while not npc.gone do
		local index = queueIndex(npc)
		if index == nil then
			standUp(npc)
			return
		end
		local spot, seat = linePlace(plot, index)
		-- Outside chair: standing in the line, got fidgety -> go and sit outside until the turn is near (place 1-2).
		if seat == nil and index > 2 then
			if npc.chair == nil and npc.patienceStage ~= nil and npc.patienceStage ~= "Calm" then
				local free = freeChair(plot, npc)
				if free then
					free:SetAttribute("ClaimedBy", npc.id)
					npc.chair = free
					say(npc, CHAIR_LINES, 3)
				end
			end
			if npc.chair then
				local front = npc.chair.CFrame * Vector3.new(0, 0, -1.8)
				spot, seat = Vector3.new(front.X, npc.chair.Position.Y - 1.55, front.Z), npc.chair
			end
		else
			releaseChair(npc)
		end
		local key = string.format("%d:%s", if seat and seat == npc.chair then 99 else index, if seat then seat:GetFullName() else "stand")
		if key ~= walkedTo then
			standUp(npc) -- the line moved up (or the bench went): get up before walking
			if not spot then
				CustomerService.Leave(npc.player, npc.id, "pathBlocked")
				return
			end
			if not walkTo(npc, spot) then
				return
			end
			if seat then
				sitDown(npc, seat)
			end
			walkedTo = key
			log.info(npc.id, "reached queue position", index, if seat then "(sitting)" else "")
		end
		if index == 1 then
			break
		end
		local waited = task.wait(Patience.PollSeconds)
		if not CustomerNpcService._updatePatience(npc, if npc.seated then waited * SIT_PATIENCE_RATE else waited, true) then
			releaseChair(npc)
			return
		end
	end
	releaseChair(npc)
	if npc.gone then
		return
	end

	-- At the counter: face the till and WAIT for the owner (no auto-pay any more). Hellos while waiting; after the patience
	-- limit the customer leaves without buying and the item goes back on the shelf.
	npc.atCounter = true
	npc.model:SetAttribute("AtCounter", true) -- lets the tests (and anything else) see who is waiting at the till
	local counter = plot:FindFirstChild("Counter")
	if counter and counter:IsA("BasePart") then
		faceToward(npc, counter.Position)
	end
	if npc.haggleOpen then
		publishHaggle(npc, quoteHaggle(npc))
	end
	refreshPrompt(npc.player)
	local waited, nextHello = 0, randomIn(Economy.QueueHelloSeconds)
	if not CustomerNpcService._updatePatience(npc, 0, true) then
		return
	end
	npc.tillSampleAt = os.clock()
	local nextAsk = 0.5 -- a haggler asks right away, then repeats until answered
	local function ask()
		local pct = math.floor((npc.haggle or 0) * 100 + 0.5)
		local template = Lines.haggle[Random.new():NextInteger(1, #Lines.haggle)]
		say(npc, { string.format(template, pct) }, 4)
	end
	while not npc.gone do
		local serving = CashierService ~= nil and CashierService.IsOpenFor(npc.player, npc.id)
		if not CustomerNpcService._tickTill(npc, os.clock()) then
			return
		end
		if serving then
			waited = 0 -- preserve the existing greeting cadence when the owner opens the till
		else
			waited += 0.25
			if npc.haggleOpen then
				if waited >= nextAsk then
					ask()
					nextAsk = waited + randomIn(Economy.HaggleRepeatSeconds)
				end
			elseif waited >= nextHello then
				say(npc, Lines.hello, 2.5)
				nextHello = waited + randomIn(Economy.QueueHelloSeconds)
			end
		end
		task.wait(Patience.PollSeconds)
	end
end

-- ===== Animations =====
-- The NPC templates carry Roblox's standard "Animate" LocalScript, but LocalScripts never run inside a workspace
-- model, so the server plays walk/idle itself. Animations a server-owned Animator plays replicate to every player.

local function animationFrom(model: Model, folderName: string, fallbackId: string): Animation
	local animate = model:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(folderName)
	local found = holder and holder:FindFirstChildWhichIsA("Animation")
	if found then
		return found -- whatever an artist put in the model wins
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = fallbackId
	return animation
end

local function startAnimations(model: Model, humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local ok, err = pcall(function()
		local idle = animator:LoadAnimation(animationFrom(model, "idle", IDLE_FALLBACK))
		local walk = animator:LoadAnimation(animationFrom(model, "walk", WALK_FALLBACK))
		idle.Looped = true
		walk.Looped = true
		idle:Play()
		-- Running fires with the current speed whenever it changes (also 0 when MoveTo ends).
		humanoid.Running:Connect(function(speed: number)
			if speed > 0.5 then
				if not walk.IsPlaying then
					walk:Play(0.2)
				end
				walk:AdjustSpeed(speed / WALK_ANIM_SPEED)
			elseif walk.IsPlaying then
				walk:Stop(0.2)
			end
		end)
	end)
	if not ok then
		log.warn("animations failed for", model.Name, err) -- the NPC still walks, it just slides
	end
end

-- CustomerService calls this (in its own thread) when a customer arrives. An error here = customer removed ("spawnFailed").
local function onSpawn(player: Player, customer)
	local plot = PlotService.GetPlot(player)
	assert(plot, "player has no plot")
	local door = pathPoint(plot, "Door")
	assert(door, `{plot.Name} has no CustomerPath.Door`)
	local templates = ServerStorage:FindFirstChild("NPCs")
	local template = templates and templates:FindFirstChild(customer.typeId)
	assert(template and template:IsA("Model"), `no ServerStorage.NPCs.{customer.typeId}`)

	-- an admin look with a body of its own (R6 or R15) replaces the template; a clothes-only look dresses it further down
	local outfit = if NpcOutfitService then NpcOutfitService.Pick(customer.typeId) else nil
	local model = (if outfit then NpcOutfitService.Body(outfit, customer.typeId, template) else nil) or template:Clone()
	model.Name = "Customer_" .. customer.id
	model:SetAttribute("CustomerId", customer.id)
	model:SetAttribute("CustomerType", customer.typeId)
	model:SetAttribute("Wish", customer.wish)
	model:SetAttribute("OwnerUserId", player.UserId)
	-- start out on the street (facing the shop) if the plot has a StreetEntry, else at the door as before
	local street = pathPoint(plot, "StreetEntry")
	if street then
		model:PivotTo(CFrame.lookAt(street + LIFT, Vector3.new(door.X, street.Y + LIFT.Y, door.Z)))
	else
		model:PivotTo(CFrame.new(door + LIFT))
	end
	-- Customers walk through each other (2026-12-02): a crowd at the door used to jam, MoveTo timed out and "route blocked" threw
	-- customers out. They still collide with the world; since 2026-12-04 they walk through players too (Init).
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = CUSTOMER_GROUP
		end
	end
	model.Parent = folder
	if outfit then
		NpcOutfitService.Dress(model, outfit) -- before the fade, so the new clothes fade in too
	end
	if street then
		fade(model, true)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	assert(humanoid, "NPC model has no Humanoid")
	local root = model.PrimaryPart
	if root then
		root:SetNetworkOwner(nil) -- the server walks it; no player's physics should move it
	end
	local typeConfig = Customers[customer.typeId]
	if typeConfig and typeConfig.walkSpeed then
		humanoid.WalkSpeed = typeConfig.walkSpeed
	end
	startAnimations(model, humanoid)

	local npc: Npc = {
		id = customer.id,
		player = player,
		typeId = customer.typeId,
		model = model,
		customerFolder = folder,
		humanoid = humanoid,
		gone = false,
		leaving = false,
		atCounter = false,
	}
	npcs[customer.id] = npc
	log.info(`{customer.typeId} {customer.id} walks into {plot.Name} (wants {customer.wish})`)
	runVisit(npc, plot)
end

-- CustomerService calls this (own thread) whenever a customer is gone, with the reason (see its header).
local reviewHistory: { [number]: { ReviewEntry } } = {}
local reviewRandom = Random.new()

local function clearReviews(player: Player)
	if type(player.UserId) == "number" then
		reviewHistory[player.UserId] = nil
	end
end

-- Server-only accessor for an approved diagnostic caller. Return detached entries.
function CustomerNpcService.GetRecentReviews(ownerUserId: number): { ReviewEntry }
	local result = {}
	for _, entry in reviewHistory[ownerUserId] or {} do
		table.insert(result, table.clone(entry))
	end
	return result
end

local function recordReview(player: Player, customerId: string, reason: string, npc: Npc?, context: ReviewContext?, now: number, random: Random?)
	local ownerUserId = player.UserId
	if type(ownerUserId) ~= "number" or (typeof(player) == "Instance" and player.Parent ~= Players) then
		return
	end
	local typeId = if npc then npc.typeId elseif context then context.typeId else nil
	local outcome = Reviews.Outcomes[reason]
	if not typeId or not outcome then
		return
	end
	local mood = if npc then npc.patienceStage or outcome.defaultMood else outcome.defaultMood
	local tone = outcome.tone
	if reason == "paid" then
		-- The existing callback lacks a terminal context. A live Mood attribute can be stale.
		local finalMood = context and context.typeId == typeId and context.finalCashierMood
		local paidTone = finalMood and Reviews.PaidTones[finalMood]
		if not (finalMood and paidTone) then
			return
		end
		mood, tone = finalMood, paidTone
	end
	local typePools = Reviews.ByType[typeId]
	local typeOutcome = typePools and typePools[reason]
	local pool = (typeOutcome and (typeOutcome[mood] or typeOutcome.default))
		or (outcome.moods and outcome.moods[mood]) or outcome.default
	local line = pool[(random or reviewRandom):NextInteger(1, #pool)]
	local history = reviewHistory[ownerUserId]
	if not history then
		history = {}
		reviewHistory[ownerUserId] = history
	end
	for _, prior in history do
		if prior.visitId == customerId then
			return
		end
	end
	table.insert(history, { visitId = customerId, typeId = typeId, reason = reason, mood = mood, tone = tone, text = line })
	if #history > Reviews.HistoryLimit then
		table.remove(history, 1)
	end
	if npc and npc.model.Parent and npc.model.Parent == npc.customerFolder then
		npc.model:SetAttribute("ReviewExpiresAt", now + Reviews.DisplaySeconds)
		npc.model:SetAttribute("ReviewText", line)
	end
end

local function removeNpc(npc: Npc, reason: string, context: ReviewContext?, now: number?)
	if npc.gone then
		return
	end
	npc.gone = true
	recordReview(npc.player, npc.id, reason, npc, context, now or workspace:GetServerTimeNow(), nil)
	clearHaggle(npc)
	if CashierService then
		CashierService.Close(npc.player, true, npc.id)
	end
	npc.model:SetAttribute("PatienceStage", nil)
	npc.model:SetAttribute("AtCounter", nil)
	log.info(npc.id, "removed:", reason)
	if reason == "playerLeft" or reason == "spawnFailed" or reason == "rigMissing" then
		removeFromQueue(npc)
		refreshPrompt(npc.player)
		npcs[npc.id] = nil
		if npc.model.Parent then
			npc.model:Destroy()
		end
		return
	end
	if reason == "declined" then
		say(npc, { "Sayang naman!", "Ay, akala ko for sale..." }, 3)
	end
	walkOut(npc, reason == "pathBlocked")
end

local function onRemoved(player: Player, customerId: string, reason: string, context: ReviewContext?)
	local npc = npcs[customerId]
	if npc then
		if reason == "paid" then
			cheerSale(npc)
		end
		removeNpc(npc, reason, context)
	elseif context then
		recordReview(player, customerId, reason, nil, context, workspace:GetServerTimeNow(), nil)
	end
end

-- ===== Cash register bubbles (called by CashierService) =====
-- Attributes on the NPC model, shown by CustomerUIController for everyone: CashierPaid = what the customer handed over
-- while the till is open (nil = closed), Mood = "Delighted" | "Happy" | "Upset" | "Angry" (kept while they walk out).
local function setCashierState(npc: Npc, paid: number?, mood: string?, now: number)
	local serving = paid ~= nil
	if npc.tillSampleAt and not npc.gone and not npc.patienceExpired and serving ~= (npc.beingServed == true) then
		settleTill(npc, now)
		npc.beingServed = serving
	end
	npc.model:SetAttribute("CashierPaid", paid)
	if mood ~= nil then
		npc.model:SetAttribute("Mood", mood)
	end
end

function CustomerNpcService.SetCashierState(customerId: string, paid: number?, mood: string?)
	local npc = npcs[customerId]
	if npc and npc.model.Parent == npc.customerFolder then
		setCashierState(npc, paid, mood, os.clock())
	end
end

-- ===== Lifecycle =====

function CustomerNpcService.Init(services)
	if not PhysicsService:IsCollisionGroupRegistered(CUSTOMER_GROUP) then
		PhysicsService:RegisterCollisionGroup(CUSTOMER_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(CUSTOMER_GROUP, CUSTOMER_GROUP, false)
	AccessGroups.passThroughPlayers(CUSTOMER_GROUP) -- and through players (2026-12-04): no more bumping into shoppers
	CustomerService = services.CustomerService
	MessService = services.MessService
	NpcOutfitService = services.NpcOutfitService
	PlotService = services.PlotService
	CashierService = services.CashierService
	InventoryService = services.InventoryService
	log.info("Init")
end

function CustomerNpcService.Start()
	local existing = workspace:FindFirstChild("Customers")
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Customers"
	folder.Parent = workspace

	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		hookCheckoutPrompt(plot)
	end
	Players.PlayerRemoving:Connect(function(player)
		queues[player] = nil
		chatBusy[player] = nil
		clearReviews(player)
	end)

	CustomerService.SetSpawnHandler(onSpawn)
	CustomerService.SetRemovedHandler(onRemoved)
	log.info("Start: customers can walk in")
end

-- The in-memory check supplies path outcomes without starting live NPCs.
CustomerNpcService._walkTo = walkTo
CustomerNpcService._claimSpot = claimSpot
CustomerNpcService._npcs = npcs -- the in-memory check adds fake customers to test claimSpot
CustomerNpcService._queuePoint = queuePoint
CustomerNpcService._linePlace = linePlace
CustomerNpcService._joinQueue = joinQueue
CustomerNpcService._queueIndex = queueIndex
CustomerNpcService._removeNpc = removeNpc
CustomerNpcService._setCashierState = setCashierState
CustomerNpcService._openTill = openTill
CustomerNpcService._clearReviews = clearReviews
CustomerNpcService._recordReview = recordReview
CustomerNpcService._quoteHaggle = quoteHaggle
CustomerNpcService._publishHaggle = publishHaggle
CustomerNpcService._resolveHaggle = resolveHaggle
CustomerNpcService._declineChance = declineChance
CustomerNpcService._startAnimations = startAnimations -- RobberService gives its NPC the same walk / idle animations

return CustomerNpcService
