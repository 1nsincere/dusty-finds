-- StaffNpcs.luau (StarterPlayerScripts.Client.StaffNpcs)
-- Purpose: shows hired staff (docs/17 stages 3 + 6) as NPCs in every shop: the Restorer at the workbench, the Merchandiser by the
-- first shelf. They walk (2026-12-12): the Restorer fetches a dirty item from the "To restore" shelf, works on it at the bench and
-- puts it on the "Ready to sell" shelf; the Merchandiser takes items from there to the empty shelf spot. With no work they stroll.
-- Visual only. It reads the plot attributes StaffService sets (StaffRestorer / StaffMerchandiser = rarity, StaffRestorerJob /
-- StaffRestorerCarry / StaffMerchandiserTrip = the walk and its server start time), so visitors see other players' staff too.
-- The server's timing never waits for the walk: a late NPC just stops, the item is already where it belongs.
-- After putting an item out the Merchandiser waits BESIDE the shelf, so customers keep the front. Looks: StaffLook.
-- Owner: Dev 3 (Sean). Depends on: StaffLook, NpcKit, Config.Items, StorageShelfController.MakeItem, PathfindingService. Started by StaffController.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Items"))
local NpcKit = require(script.Parent:WaitForChild("NpcKit"))
local StaffLook = require(script.Parent:WaitForChild("StaffLook"))
local StorageShelfController = require(script.Parent:WaitForChild("Controllers"):WaitForChild("StorageShelfController"))

local StaffNpcs = {}

local DEBUG = RunService:IsStudio()
local TICK = 0.5
local SHOW_WITHIN = 140 -- studs from the camera; further shops don't draw their staff
local HIDE_NEAR_BENCH = 4.5 -- the Restorer steps away while the local player stands at the bench (keeps the minigame view clear)
local BUBBLE_EVERY = { 12, 20 } -- seconds between work lines
local BUBBLE_SECONDS = 4
local STROLL_EVERY = { 7, 15 } -- seconds between walks when there is no work
local STROLL_SPEED = 6 -- studs per second
local MIN_SPEED, MAX_SPEED = 7, 20 -- a working walk picks its speed so it arrives on time, inside these
local RUN_ABOVE = 13 -- studs per second: faster than this plays the run animation
local HOLD_ANIMATION = "rbxassetid://507768375" -- Roblox's R15 "holding a tool" arm pose

-- {item} = the item being restored
local LINES = {
	RestorerBusy = {
		"Ako na bahala sa {item}, boss 💪",
		"Konting kuskos pa sa {item}...",
		"Grabe yung dumi nito, pero kaya 'to",
		"Ingat na ingat ako dito, promise",
		"Pag natapos 'to, parang bago na talaga",
	},
	RestorerIdle = {
		"Wala na akong lilinisin, boss 😅",
		"Sino next? Dala ka pa ng box",
		"Break muna ako ha, saglit lang",
	},
	RestorerDone = { "Tapos na, boss! ✨", "Ayan, ang linis na!", "Done na po! Check mo" },
	MerchandiserListed = { "Ayan, may bago sa shelf!", "Display ko 'to, sure benta", "Puno na ulit, boss 👌" },
	Merchandiser = {
		"Ayusin ko lang 'tong display",
		"Benta tayo today, boss!",
		"Dapat nasa harap yung maganda",
		"Sana may bumili na, sayang 'to",
	},
}

type Npc = {
	body: any, role: string, rarity: string, plot: Model,
	home: CFrame, -- where they stand with nothing to do (floor CFrame, facing the work)
	cf: CFrame, -- where they are now (floor)
	token: number, -- goes up with every new task: an older walk sees it and stops
	path: { Vector3 }?, speed: number, -- the walk in progress
	busy: boolean, nextStroll: number,
	carry: Model?, -- item in their hands
	onBench: Model?, -- item they are working on
	hold: AnimationTrack?,
	nextLine: number, bubbleUntil: number,
}

local folder: Folder
local rng = Random.new()
local sounds: any = nil -- SoundController, passed in by StaffController (nil = silent)

-- a short 3D sound at the NPC (only heard near the shop)
local function playAt(name: string, npc: any)
	local root = npc.body and npc.body.model and npc.body.model.PrimaryPart
	if sounds and root then
		sounds.Play(name, root)
	end
end
local staff: { [Model]: { Restorer: Npc?, Merchandiser: Npc?, jobKey: string, carryKey: string, tripKey: string, lastListed: number? } } = {}

local function log(...)
	if DEBUG then
		print("[StaffNpcs]", ...)
	end
end

local function line(kind: string, item: string?): string
	local pool = LINES[kind]
	local text = pool[rng:NextInteger(1, #pool)]
	return (string.gsub(text, "{item}", item or "item"))
end

-- The floor under `pos` (ignores NPCs and the bench itself), or nil.
local function floorAt(pos: Vector3, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -10, 0), params)
	return hit and hit.Position
end

-- Room to stand at `pos`? (solid visible parts only; people don't count, they move on)
local function clear(pos: Vector3, ignore: Instance?): boolean
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(1.6, 4, 1.6)) do
		if part.CanCollide and part.Transparency < 1 and not (ignore and part:IsDescendantOf(ignore)) then
			local model = part:FindFirstAncestorOfClass("Model")
			if not (model and model:FindFirstChildOfClass("Humanoid")) then
				return false
			end
		end
	end
	return true
end

-- A shelf's long direction and the way off its front (the side where the customers' StandSpot is), or nil.
local function shelfAxes(shelf: BasePart): (Vector3?, Vector3?)
	local standSpot = shelf:FindFirstChild("StandSpot")
	if not (standSpot and standSpot:IsA("Attachment")) then
		return nil, nil
	end
	local along = if shelf.Size.X > shelf.Size.Z then shelf.CFrame.RightVector else shelf.CFrame.LookVector
	local off = (standSpot.WorldPosition - shelf.Position) * Vector3.new(1, 0, 1)
	return along, (off - along * off:Dot(along)).Unit
end

-- Out of the customers' way: at the end of the shelf, facing the shop. If the end is blocked (a wall, the next shelf), close to
-- the shelf's corner instead; never in front of the middle, where the customers look at the items.
-- side = which end to try first (1 or -1).
local function besideShelf(shelf: BasePart, side: number?): CFrame?
	local along, out = shelfAxes(shelf)
	if along == nil or out == nil then
		return nil
	end
	local long, deep = math.max(shelf.Size.X, shelf.Size.Z) / 2, math.min(shelf.Size.X, shelf.Size.Z) / 2
	local floorY = shelf.Position.Y - shelf.Size.Y / 2
	for _, try in { { long + 1.5, 0 }, { -long - 1.5, 0 }, { long + 0.7, deep + 1.1 }, { -long - 0.7, deep + 1.1 }, { long - 0.8, deep + 1.1 }, { 0.8 - long, deep + 1.1 } } do
		local spot = shelf.Position + along * try[1] * (side or 1) + out * try[2]
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { folder }
		local hit = workspace:Raycast(Vector3.new(spot.X, floorY + 2.5, spot.Z), Vector3.new(0, -5, 0), params)
		if hit and math.abs(hit.Position.Y - floorY) < 1 and clear(hit.Position) then
			return CFrame.lookAlong(hit.Position, out)
		end
	end
	return nil
end

-- Where each role stands in `plot` (a CFrame on the floor, facing the work), or nil.
local function standFor(plot: Model, role: string): CFrame?
	if role == "Restorer" then
		local benches = plot:FindFirstChild("Benches")
		local bench = benches and benches:FindFirstChild("Bench1")
		if not (bench and bench:IsA("BasePart")) then
			return nil
		end
		local spot = (bench.CFrame * CFrame.new(0, 0, -3.2)).Position -- the side the bench camera looks from
		local floor = floorAt(spot, { bench, folder })
		if floor == nil then
			return nil
		end
		return CFrame.lookAt(floor, Vector3.new(bench.Position.X, floor.Y, bench.Position.Z))
	end
	local shelves = plot:FindFirstChild("Shelves")
	local shelf = shelves and shelves:FindFirstChild("Shelf1")
	return if shelf and shelf:IsA("BasePart") then besideShelf(shelf) else nil
end

-- The first free standing place in front of a shelf spot: straight ahead, else a bit along the shelf. out = the way off the shelf.
local function standBefore(target: Vector3, out: Vector3, distance: number, nearY: number): CFrame
	local along = Vector3.new(0, 1, 0):Cross(out)
	local first = nil
	for _, slide in { 0, -2.3, 2.3, -4.6, 4.6, -6.9, 6.9 } do
		local spot = target + out * distance + along * slide
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { folder }
		local hit = workspace:Raycast(Vector3.new(spot.X, nearY + 2.5, spot.Z), Vector3.new(0, -5, 0), params)
		local floor = if hit then hit.Position else Vector3.new(spot.X, nearY, spot.Z)
		local cf = CFrame.lookAt(floor, floor - out)
		first = first or cf
		if hit and math.abs(hit.Position.Y - nearY) < 1 and clear(floor) then
			return cf
		end
	end
	return first :: CFrame
end

local function floorTop(plot: Model): number
	local floor = plot:FindFirstChild("Floor")
	return if floor and floor:IsA("BasePart") then floor.Position.Y + floor.Size.Y / 2 else plot:GetPivot().Position.Y
end

-- In front of a storage room slot (they look into the room), or nil while it is not streamed in.
local function storageStand(plot: Model, index: number): CFrame?
	local shelves = plot:FindFirstChild("StorageShelves")
	local slot = shelves and shelves:FindFirstChild("Slot" .. index)
	if not (slot and slot:IsA("BasePart")) then
		return nil
	end
	return standBefore(slot.Position, slot.CFrame.LookVector, 2.6, floorTop(plot))
end

-- The shelf a display spot is on, and the spot.
local function shelfOfSlot(plot: Model, index: number): (BasePart?, BasePart?)
	local slots, shelves = plot:FindFirstChild("DisplaySlots"), plot:FindFirstChild("Shelves")
	local slot = slots and slots:FindFirstChild("Slot" .. index)
	if not (slot and slot:IsA("BasePart") and shelves) then
		return nil, nil
	end
	local best: BasePart?, bestDistance = nil, 12
	for _, shelf in shelves:GetChildren() do
		if shelf:IsA("BasePart") and (shelf.Position - slot.Position).Magnitude < bestDistance then
			best, bestDistance = shelf, (shelf.Position - slot.Position).Magnitude
		end
	end
	return best, slot
end

-- In front of a display spot: on the side of its shelf where the customers stand (only while putting something down).
local function displayStand(plot: Model, index: number): CFrame?
	local shelf, slot = shelfOfSlot(plot, index)
	if shelf == nil or slot == nil then
		return nil
	end
	local _, out = shelfAxes(shelf)
	if out == nil then
		return nil
	end
	return standBefore(slot.Position, out, math.min(shelf.Size.X, shelf.Size.Z) / 2 + 2.6, shelf.Position.Y - shelf.Size.Y / 2)
end

local function dropCarry(npc: Npc)
	if npc.carry then
		npc.carry:Destroy()
		npc.carry = nil
	end
	if npc.hold then
		npc.hold:Stop(0.2)
	end
end

local function dropBench(npc: Npc)
	if npc.onBench then
		npc.onBench:Destroy()
		npc.onBench = nil
	end
end

local function remove(npc: Npc?)
	if npc then
		npc.token += 1
		dropCarry(npc)
		dropBench(npc)
		npc.body.model:Destroy()
	end
end

local function spawnNpc(plot: Model, role: string, rarity: string): Npc?
	local stand = standFor(plot, role)
	if stand == nil then
		log(plot.Name, role, "has no place to stand")
		return nil
	end
	local body = StaffLook.Make(role, rarity, `{StaffLook.ICON[role]} {role} · {rarity}`)
	if body == nil then
		return nil
	end
	body.model:PivotTo(stand * CFrame.new(0, body.rootOffset, 0))
	local now = os.clock()
	return {
		body = body, role = role, rarity = rarity, plot = plot, home = stand, cf = stand, token = 0, path = nil, speed = 0,
		busy = false, nextStroll = now + rng:NextNumber(2, 5), carry = nil, onBench = nil, hold = nil,
		nextLine = now + rng:NextNumber(3, 8), bubbleUntil = 0,
	}
end

-- ===== walking =====

-- Starts a new task: every older walk stops and the hands are empty.
local function newTask(npc: Npc): number
	npc.token += 1
	npc.path = nil
	dropCarry(npc)
	return npc.token
end

local function holdItem(npc: Npc, itemId: string, golden: boolean, clean: boolean)
	dropCarry(npc)
	local item = StorageShelfController.MakeItem(itemId, golden, clean)
	item.Parent = folder
	npc.carry = item
	if npc.hold == nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = HOLD_ANIMATION
		local ok, track = pcall(function()
			return npc.body.animator:LoadAnimation(animation)
		end)
		if ok and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			npc.hold = track
		end
	end
	if npc.hold then
		npc.hold:Play(0.2)
	end
end

local function pathLength(from: Vector3, points: { Vector3 }): number
	local total, at = 0, from
	for _, p in points do
		total += (p - at).Magnitude
		at = p
	end
	return total
end

-- Inside the storage room (plot-local corner behind its front and side walls; the same in every shop)?
local function inStorage(plot: Model, pos: Vector3): boolean
	local floor = plot:FindFirstChild("Floor")
	if not (floor and floor:IsA("BasePart")) then
		return false
	end
	local at = floor.CFrame:PointToObjectSpace(pos)
	return at.X > 11.5 and at.Z > 9
end

-- Walks to `goal` and turns the way it faces. Yields. seconds = be there in this time (nil = stroll). Returns false if a newer
-- task took over.
local function walk(npc: Npc, token: number, goal: CFrame?, seconds: number?): boolean
	if goal == nil then
		return npc.token == token
	end
	local started = os.clock()
	local from, to = npc.cf.Position, goal.Position
	if (to - from).Magnitude < 0.5 then -- already there (the pathfinder calls a walk to the same spot "NoPath")
		npc.cf = CFrame.lookAlong(from, goal.LookVector)
		return true
	end
	local points = nil
	local path = PathfindingService:CreatePath({ AgentRadius = 1, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4 })
	local ok = false
	for try = 1, 2 do -- a shop that is still loading in can fail once: one more look a moment later
		ok = pcall(function()
			path:ComputeAsync(from + Vector3.new(0, 0.5, 0), to + Vector3.new(0, 0.5, 0))
		end)
		if npc.token ~= token then
			return false
		end
		if (ok and path.Status == Enum.PathStatus.Success) or try == 2 then
			break
		end
		task.wait(0.4)
		if npc.token ~= token then
			return false
		end
	end
	if ok and path.Status == Enum.PathStatus.Success then
		points = {}
		for i, waypoint in path:GetWaypoints() do
			if i > 1 then
				table.insert(points, waypoint.Position)
			end
		end
		table.insert(points, to)
	else
		-- no route found (e.g. the shop is still streaming in): straight there, through the storage room door if it is in between
		log(npc.plot.Name, npc.role, "no path", path.Status.Name, "from", from, "to", to)
		if seconds == nil then
			return true -- only a stroll: stay here instead of cutting through the furniture
		end
		local room = npc.plot:FindFirstChild("StorageRoom")
		local door = room and room:FindFirstChild("Lintel")
		points = if door and door:IsA("BasePart") and inStorage(npc.plot, from) ~= inStorage(npc.plot, to) then { Vector3.new(door.Position.X, from.Y, door.Position.Z), to } else { to }
	end
	local length = pathLength(from, points)
	npc.speed = if seconds then math.clamp(length / math.max(seconds - (os.clock() - started), 0.1), MIN_SPEED, MAX_SPEED) else STROLL_SPEED
	npc.path = points
	while npc.token == token and npc.path ~= nil do
		task.wait()
	end
	if npc.token ~= token then
		return false
	end
	npc.cf = CFrame.lookAlong(npc.cf.Position, goal.LookVector)
	return true
end

-- One frame of every staff NPC on screen: along the path, legs, and the item in their hands.
local function stepNpc(npc: Npc, dt: number)
	local model = npc.body.model
	if model.Parent == nil then
		return
	end
	local path = npc.path
	if path then
		local left = npc.speed * dt
		local pos = npc.cf.Position
		local look = npc.cf.LookVector
		while left > 0 and #path > 0 do
			local to = path[1] - pos
			if to.Magnitude <= left then
				left -= to.Magnitude
				pos = table.remove(path, 1) :: Vector3
			else
				pos += to.Unit * left
				left = 0
			end
			local flat = to * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.05 then
				look = flat.Unit
			end
		end
		-- turn smoothly instead of snapping at every corner
		local turned = npc.cf.LookVector:Lerp(look, math.min(1, dt * 10))
		npc.cf = CFrame.lookAlong(pos, if turned.Magnitude > 0.1 then turned.Unit else look)
		if #path == 0 then
			npc.path = nil
		end
	end
	NpcKit.Play(npc.body, if npc.path == nil then "idle" elseif npc.speed > RUN_ABOVE then "run" else "walk")
	local root = npc.cf * CFrame.new(0, npc.body.rootOffset, 0)
	model:PivotTo(root)
	if npc.carry then
		npc.carry:PivotTo(root * CFrame.new(0.5, -0.2, -1.7))
	end
end

local function say(npc: Npc, text: string, now: number)
	NpcKit.SetBubble(npc.body, text)
	npc.bubbleUntil = now + BUBBLE_SECONDS
	npc.nextLine = now + rng:NextNumber(BUBBLE_EVERY[1], BUBBLE_EVERY[2])
end

-- ===== the work =====

local function split(info: any): { string }
	return if type(info) == "string" and info ~= "" then string.split(info, "|") else {}
end

local function waitUntil(npc: Npc, token: number, serverTime: number): boolean
	while npc.token == token and workspace:GetServerTimeNow() < serverTime do
		task.wait(0.1)
	end
	return npc.token == token
end

-- A slot on one half of the storage shelves. wantEmpty = a free one to put something down.
local function storageSlot(plot: Model, ready: boolean, wantEmpty: boolean): number
	local shelves = plot:FindFirstChild("StorageShelves")
	local best = nil
	for _, slot in (shelves and shelves:GetChildren() or {}) do
		local index = slot:GetAttribute("SlotIndex")
		if type(index) == "number" and (slot:GetAttribute("Ready") == true) == ready and slot:GetAttribute("Annex") ~= true
			and (not wantEmpty or slot:GetAttribute("ItemId") == nil) and (best == nil or index < best) then
			best = index
		end
	end
	return best or (if ready then 9 else 1)
end

-- Merchandiser: start | item | golden | storage slot | display slot | pick up after | place after
local function runTrip(npc: Npc, info: { string })
	local token = newTask(npc)
	npc.busy = true
	local start = tonumber(info[1]) or 0
	local from, to = tonumber(info[4]) or 0, tonumber(info[5]) or 1
	local pickAt, placeAt = start + (tonumber(info[6]) or 0), start + (tonumber(info[7]) or 0)
	if from == 0 then
		from = storageSlot(npc.plot, true, false)
	end
	if not walk(npc, token, storageStand(npc.plot, from), pickAt - workspace:GetServerTimeNow()) or not waitUntil(npc, token, pickAt) then
		return
	end
	holdItem(npc, info[2], info[3] == "true", true)
	walk(npc, token, displayStand(npc.plot, to), placeAt - workspace:GetServerTimeNow() - 0.3)
	-- the server ends the trip (syncPlot then empties the hands): nothing to wait for here
end

-- Restorer: start | item | golden | storage slot | pick up after | finish after
local function runJob(npc: Npc, info: { string })
	local token = newTask(npc)
	dropBench(npc)
	npc.busy = true
	local pickAt = (tonumber(info[1]) or 0) + (tonumber(info[5]) or 0)
	local from = tonumber(info[4]) or 0
	if from == 0 then
		from = storageSlot(npc.plot, false, false)
	end
	if workspace:GetServerTimeNow() < pickAt + 3 then -- else they are already at work (I just walked in): straight to the bench
		if not walk(npc, token, storageStand(npc.plot, from), pickAt - workspace:GetServerTimeNow()) or not waitUntil(npc, token, pickAt) then
			return
		end
		holdItem(npc, info[2], info[3] == "true", false)
		if not walk(npc, token, npc.home, 3) then
			return
		end
	else
		npc.cf = npc.home
	end
	dropCarry(npc)
	local benches = npc.plot:FindFirstChild("Benches")
	local bench = benches and benches:FindFirstChild("Bench1")
	if bench and bench:IsA("BasePart") then
		local item = StorageShelfController.MakeItem(info[2], info[3] == "true", false)
		local top = Vector3.new(bench.Position.X, bench.Position.Y + bench.Size.Y / 2, bench.Position.Z) - npc.home.LookVector * 0.5
		item:PivotTo(CFrame.lookAlong(top, -npc.home.LookVector))
		npc.onBench = item -- updateNpc shows and hides it together with the Restorer
	end
end

-- Restorer, just finished: start | item | golden | seconds
local function runCarry(npc: Npc, info: { string })
	local token = newTask(npc)
	dropBench(npc)
	npc.busy = true
	local untilAt = (tonumber(info[1]) or 0) + (tonumber(info[4]) or 0)
	NpcKit.Emote(npc.body, "cheer")
	playAt("restored", npc)
	if not waitUntil(npc, token, (tonumber(info[1]) or 0) + 1.5) then
		return
	end
	holdItem(npc, info[2], info[3] == "true", true)
	walk(npc, token, storageStand(npc.plot, storageSlot(npc.plot, true, true)), untilAt - workspace:GetServerTimeNow() - 0.3)
end

-- Nothing to do: wander to a shelf, look at it, tidy up.
local function stroll(npc: Npc)
	local token = newTask(npc)
	local goal = nil
	if npc.role == "Merchandiser" then
		local open = {}
		local slots = npc.plot:FindFirstChild("DisplaySlots")
		local ground = floorTop(npc.plot)
		for _, slot in (slots and slots:GetChildren() or {}) do
			if slot:IsA("BasePart") and slot:GetAttribute("Enabled") == true and slot.Position.Y - ground < 8 then
				table.insert(open, slot:GetAttribute("SlotIndex"))
			end
		end
		local shelf: BasePart? = nil
		if #open > 0 then
			shelf = shelfOfSlot(npc.plot, open[rng:NextInteger(1, #open)])
		end
		if rng:NextNumber() < 0.3 then
			goal = storageStand(npc.plot, storageSlot(npc.plot, true, false)) -- a look at what is ready to sell
		else
			goal = shelf and besideShelf(shelf, if rng:NextNumber() < 0.5 then 1 else -1) or npc.home -- beside a shelf, never in front of it
		end
	else
		goal = if rng:NextNumber() < 0.7 then storageStand(npc.plot, rng:NextInteger(1, 16)) else npc.home
	end
	if walk(npc, token, goal, nil) then
		NpcKit.Emote(npc.body, "point")
		npc.nextStroll = os.clock() + rng:NextNumber(STROLL_EVERY[1], STROLL_EVERY[2])
	end
end

-- The item is on the shelf: a moment to look at it, then out of the customers' way, beside that shelf.
local function stepAside(npc: Npc, slot: number)
	local token = newTask(npc)
	task.wait(0.8)
	local shelf = shelfOfSlot(npc.plot, slot)
	if npc.token == token and walk(npc, token, shelf and besideShelf(shelf) or npc.home, 2) then
		npc.nextStroll = os.clock() + rng:NextNumber(STROLL_EVERY[1], STROLL_EVERY[2])
	end
end

local function updateNpc(npc: Npc, show: boolean, now: number)
	local model = npc.body.model
	if show ~= (model.Parent ~= nil) then
		model.Parent = if show then folder else nil
		NpcKit.SetTag(npc.body, show)
		if show then
			npc.body.playing = nil -- a body taken out of the world stops its tracks: start the idle again
		end
	end
	if npc.onBench then
		npc.onBench.Parent = if show then folder else nil
	end
	if npc.carry then
		npc.carry.Parent = if show then folder else nil
	end
	if npc.bubbleUntil > 0 and now > npc.bubbleUntil then
		npc.bubbleUntil = 0
		NpcKit.SetBubble(npc.body, nil)
	end
end

-- The Restorer gives way at the bench: while I stand there, or while the shop's owner restores by hand on it.
local function benchTaken(npc: Npc, myRoot: BasePart?): boolean
	if (npc.cf.Position - npc.home.Position).Magnitude > 4 then
		return false
	end
	local benches = npc.plot:FindFirstChild("Benches")
	local bench = benches and benches:FindFirstChild("Bench1")
	if bench and bench:GetAttribute("InUse") ~= nil then
		return true
	end
	if myRoot == nil then
		return false
	end
	-- flat distance: the root sits 3-7 studs above the floor point depending on the avatar
	local d = myRoot.Position - npc.home.Position
	return Vector2.new(d.X, d.Z).Magnitude < HIDE_NEAR_BENCH and math.abs(d.Y) < 10
end

local function textOf(plot: Model, name: string): string
	local value = plot:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

local function syncRestorer(plot: Model, entry: any, npc: Npc, now: number)
	local job, carry = textOf(plot, "StaffRestorerJob"), textOf(plot, "StaffRestorerCarry")
	if carry ~= entry.carryKey or job ~= entry.jobKey then
		entry.carryKey, entry.jobKey = carry, job
		if carry ~= "" then
			say(npc, line("RestorerDone"), now)
			task.spawn(runCarry, npc, split(carry))
		elseif job ~= "" then
			task.spawn(runJob, npc, split(job))
		else -- the carry is over, or I restored the item myself
			newTask(npc)
			dropBench(npc)
			npc.busy = false
			npc.nextStroll = now + rng:NextNumber(1, 3)
		end
	elseif now > npc.nextLine then
		local item = split(job)[2]
		local def = item and Items[item]
		say(npc, if item then line("RestorerBusy", def and def.name or item) else line("RestorerIdle"), now)
	end
	if npc.onBench and npc.path == nil and rng:NextNumber() < 0.15 then
		NpcKit.Emote(npc.body, "point") -- working on it
	end
end

local function syncMerchandiser(plot: Model, entry: any, npc: Npc, now: number)
	local trip = textOf(plot, "StaffMerchandiserTrip")
	-- the server bumps StaffMerchandiserListed each time this Merchandiser puts an item out
	local value = plot:GetAttribute("StaffMerchandiserListed")
	local listed = if type(value) == "number" then value else 0
	if trip ~= entry.tripKey then
		local old = split(entry.tripKey)
		entry.tripKey = trip
		if trip ~= "" then
			task.spawn(runTrip, npc, split(trip))
		else
			npc.busy = false
			npc.nextStroll = now + 60 -- stepAside sets the real time when it arrives
			task.spawn(stepAside, npc, tonumber(old[5]) or 1)
		end
	end
	if entry.lastListed ~= nil and listed > entry.lastListed then
		say(npc, line("MerchandiserListed"), now)
		NpcKit.Emote(npc.body, "point")
		playAt("click", npc)
	elseif now > npc.nextLine then
		say(npc, line("Merchandiser"), now)
	end
	entry.lastListed = listed
end

local function syncPlot(plot: Model, camPos: Vector3, myRoot: BasePart?, now: number)
	local entry = staff[plot]
	if entry == nil then
		entry = { jobKey = "", carryKey = "", tripKey = "" }
		staff[plot] = entry
	end
	for _, role in { "Restorer", "Merchandiser" } do
		local rarity = textOf(plot, "Staff" .. role)
		local npc = entry[role]
		if npc and npc.rarity ~= rarity then
			remove(npc)
			npc = nil
			entry[role] = nil
		end
		if npc == nil and rarity ~= "" then
			npc = spawnNpc(plot, role, rarity)
			entry[role] = npc
			if npc then
				log(plot.Name, role, rarity, "on duty")
				if role == "Restorer" then
					entry.jobKey, entry.carryKey = "", ""
				else
					entry.tripKey, entry.lastListed = "", nil
				end
			end
		end
		if npc then
			if (npc.home.Position - camPos).Magnitude >= SHOW_WITHIN then
				if npc.body.model.Parent ~= nil then -- too far away: forget the walk, pick the work up again when I come back
					newTask(npc)
					dropBench(npc)
					npc.busy = false
					npc.cf = npc.home
					updateNpc(npc, false, now)
				end
				if role == "Restorer" then
					entry.jobKey, entry.carryKey = "", ""
				else
					entry.tripKey, entry.lastListed = "", nil
				end
			else
				updateNpc(npc, not (role == "Restorer" and benchTaken(npc, myRoot)), now)
				if role == "Restorer" then
					syncRestorer(plot, entry, npc, now)
				else
					syncMerchandiser(plot, entry, npc, now)
				end
				if not npc.busy and npc.path == nil and now > npc.nextStroll then
					npc.nextStroll = now + 60 -- stroll() sets the real time when it arrives
					task.spawn(stroll, npc)
				end
			end
		end
	end
end

function StaffNpcs.Start(soundController: any?)
	sounds = soundController
	if not NpcKit.LoadLooks() then
		log("no looks: staff NPCs off")
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "StaffNpcs"
	folder.Parent = workspace
	local plots = workspace:WaitForChild("Plots", 30)
	if plots == nil then
		return
	end
	RunService.Heartbeat:Connect(function(dt)
		for _, entry in staff do
			if entry.Restorer then
				stepNpc(entry.Restorer, dt)
			end
			if entry.Merchandiser then
				stepNpc(entry.Merchandiser, dt)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			local camPos = workspace.CurrentCamera.CFrame.Position
			local character = Players.LocalPlayer.Character
			local myRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			for _, plot in plots:GetChildren() do
				if plot:IsA("Model") then
					local ok, err = pcall(syncPlot, plot, camPos, myRoot, now)
					if not ok then
						warn("[StaffNpcs] plot", plot.Name, err)
					end
				end
			end
		end
	end)
	log("ready")
end

return StaffNpcs
