-- ParkLifeController.luau (StarterPlayerScripts.Client.Controllers.ParkLifeController)
-- Purpose: the Bayan park comes alive (docs/21 sections 3.1 + 3.2). Named cast members (Config.Cast) and extras walk in over the
-- bridges, sit on the benches, chat in pairs of friends, buy at the kiosks, play tag round the tree, pose for photos and read the
-- Chismis Board, then walk out again; kiosk staff stand behind their counters during market hours.
-- Like the townsfolk it is SHARED and FREE: who is where is a pure function of the server clock, so every player sees the same
-- scene with no server work and nothing sent over the network. Cosmetic only: no collisions, no clicks, no money.
-- Performance (docs/21 section 8): nothing is built until the camera is within ParkLife.ActiveWithin of the park (lazy-loaded by
-- Client Main near the park), bodies animate only within AnimateWithin, bubbles / name tags only within BubbleRange, and phones /
-- Reduce effects get about half the people.
-- Owner: Dev 2 (Dwayne), built by Claude 2026-12-08. Depends on: Config.Cast, Config.ParkLife, Shared.Hours, ClientState,
-- ReplicatedStorage.Assets.Townsfolk (looks), Workspace.CanalTownWow.BayanPark (benches, kiosks, arches, board).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Cast = require(Config:WaitForChild("Cast"))
local ParkLife = require(Config:WaitForChild("ParkLife"))
local Hours = require(ReplicatedStorage.Shared:WaitForChild("Hours"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local ParkLifeController = {}
local DEBUG = RunService:IsStudio()
local SEED = 20261208 -- change on purpose to reshuffle the park; must be the same on every client
local FAR_UPDATE = 0.3
local updatePond: (number, Vector3) -> ()

local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))
type Person = NpcKit.Person
type Body = NpcKit.Body
local castPerson, makeBody, play, emote, setBubble, setTag = NpcKit.CastPerson, NpcKit.MakeBody, NpcKit.Play, NpcKit.Emote, NpcKit.SetBubble, NpcKit.SetTag
local function extraPerson(rng: Random, name: string?): Person
	return NpcKit.ExtraPerson(rng, ParkLife.ExtraLooks, name)
end
local function lineFor(person: Person?, kind: string, k: number, friend: string?): string?
	return NpcKit.LineFor(person, kind, k, friend, ParkLife.Lines)
end
NpcKit.BubbleRange = ParkLife.BubbleRange

local function log(...)
	if DEBUG then
		print("[ParkLifeController]", ...)
	end
end

local folder: Folder? = nil

-- ===== the map =====
type Slot = {
	id: string,
	kind: string, -- sit / chat / buy / photo / read / play / staff / eat (buy also covers the plaza food carts)
	index: number, -- position in the rotating list (0 = fixed)
	stand: CFrame, -- where the person stands / sits (root at ground level, facing the right way)
	path: { Vector3 }, -- entrance -> arch -> spot (walk in forward, walk out backward)
	partner: Slot?, -- chat pairs
	stagger: number,
	leaveStagger: number,
	body: Body?,
	staffName: string?,
	orbitPhase: number?,
	seat: Seat?, -- sit / eat: the real Seat under them; when a player sits there, the NPC stands aside instead
	aside: CFrame?, -- where they stand while their seat is taken (worked out the first time it is needed)
}

-- while a player has their seat: stand next to it, facing the same way, and say so
-- Marco / Giulia (Cast foreigner = true): their chats with a Pinoy use ParkLife.Convos
local function isVisitor(person: Person?): boolean
	local p = person and Cast.People[person.key]
	return p ~= nil and p.foreigner == true
end

local SEAT_TAKEN_LINES = { "Ay, may nakaupo na pala.", "Sige, dito na lang ako, et.", "Upo ka lang, oks lang!", "Ikaw na, lods." }
local ASIDE = { sit = CFrame.new(3.4, 0, -0.8), eat = CFrame.new(1.5, 0, 2.1) } -- bench: by its end; chair: behind, to one side

local slots: { Slot } = {}
local rotating: { Slot } = {}
local centre: Vector3? = nil
local entrances: { { dir: Vector3, outer: Vector3, over: { Vector3 }, arch: Vector3 } } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function ground(p: Vector3): Vector3
	local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 30, p.Z), Vector3.new(0, -60, 0), rayParams)
	return if hit then hit.Position else p
end

local function polar(r: number, deg: number): Vector3
	local c = centre :: Vector3
	local a = math.rad(deg)
	return ground(Vector3.new(c.X + math.cos(a) * r, c.Y, c.Z + math.sin(a) * r))
end

local function pathTo(spot: Vector3): { Vector3 }
	local c = centre :: Vector3
	local dir = Vector3.new(spot.X - c.X, 0, spot.Z - c.Z)
	local best, bestDot = entrances[1], -math.huge
	for _, e in entrances do
		local d = if dir.Magnitude > 0.1 then e.dir:Dot(dir.Unit) else 0
		if d > bestDot then
			best, bestDot = e, d
		end
	end
	-- over = points down the humpback bridge (canal-style arch), so walkers follow it instead of cutting through
	local path = { best.outer }
	for _, p in best.over do
		table.insert(path, p)
	end
	table.insert(path, best.arch)
	table.insert(path, spot)
	return path
end

local function reducedMode(): boolean
	return (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) or ClientState.Get("settings.reduceEffects") == true
end

local function buildSlots(): boolean
	local town = workspace:FindFirstChild("CanalTownWow")
	local park = town and town:FindFirstChild("BayanPark")
	local tree = town and town:FindFirstChild("ChristmasTree")
	if park == nil then
		return false
	end
	local filter = { park, town:FindFirstChild("Park") }
	rayParams.FilterDescendantsInstances = filter
	local attr = park:GetAttribute("Centre")
	centre = if typeof(attr) == "Vector3" then attr elseif tree and tree:IsA("Model") then tree:GetPivot().Position else nil
	if centre == nil then
		return false
	end
	local c = centre :: Vector3
	for _, arch in (park:FindFirstChild("Arches") and park.Arches:GetChildren() or {}) do
		if arch:IsA("Model") then
			local p = arch:GetPivot().Position
			local dir = Vector3.new(p.X - c.X, 0, p.Z - c.Z).Unit
			table.insert(entrances, {
				dir = dir,
				outer = ground(Vector3.new(c.X, c.Y, c.Z) + dir * 44),
				over = { ground(Vector3.new(c.X, c.Y, c.Z) + dir * 36.5), ground(Vector3.new(c.X, c.Y, c.Z) + dir * 32.5) },
				arch = ground(Vector3.new(c.X, c.Y, c.Z) + dir * 29),
			})
		end
	end
	if #entrances == 0 then
		return false
	end
	local reduced = reducedMode()
	local n = 0
	local function add(kind: string, id: string, stand: CFrame, rotatingSlot: boolean): Slot
		n += 1
		local s: Slot = { id = id, kind = kind, index = 0, stand = stand, path = pathTo(stand.Position), partner = nil,
			stagger = (n * 5) % ParkLife.Stagger, leaveStagger = (n * 7 + 3) % ParkLife.Stagger, body = nil }
		table.insert(slots, s)
		if rotatingSlot then
			table.insert(rotating, s)
			s.index = #rotating
		end
		return s
	end
	local function facingPoint(pos: Vector3, target: Vector3): CFrame
		return CFrame.lookAt(pos, Vector3.new(target.X, pos.Y, target.Z))
	end
	-- sit: benches (the bench front faces the tree)
	local benches = park:FindFirstChild("Benches")
	for _, name in (if reduced then ParkLife.BenchesReduced else ParkLife.Benches) do
		local bench = benches and benches:FindFirstChild(name)
		if bench and bench:IsA("Model") then
			local s = add("sit", "sit:" .. name, bench:GetPivot() * CFrame.new(0, 1.65, 0.1), true)
			s.seat = bench:FindFirstChildWhichIsA("Seat", true)
		end
	end
	-- chat: pairs of friends facing each other
	for i, spot in ParkLife.ChatSpots do
		if reduced and i > ParkLife.ChatSpotsReduced then
			break
		end
		local mid = polar(spot.r, spot.deg)
		local tangent = Vector3.new(-math.sin(math.rad(spot.deg)), 0, math.cos(math.rad(spot.deg)))
		local a, b = mid + tangent * 1.7, mid - tangent * 1.7
		local sa = add("chat", "chat:" .. i .. "a", facingPoint(a, b), true)
		local sb = add("chat", "chat:" .. i .. "b", facingPoint(b, a), true)
		sa.partner, sb.partner = sb, sa
	end
	-- buy + staff: kiosks
	local kiosks = park:FindFirstChild("Kiosks")
	for _, kiosk in (kiosks and kiosks:GetChildren() or {}) do
		if kiosk:IsA("Model") then
			local pivot = kiosk:GetPivot()
			local front = ground((pivot * CFrame.new(0, 0, -4.6)).Position)
			add("buy", "buy:" .. kiosk.Name, facingPoint(front, pivot.Position), true)
			local stall = kiosk:GetAttribute("Stall")
			local behind = ground((pivot * CFrame.new(0, 0, 1.1)).Position)
			local staff = add("staff", "staff:" .. kiosk.Name, CFrame.lookAt(behind, behind + pivot.LookVector), false)
			staff.staffName = if type(stall) == "string" then ParkLife.KioskStaff[stall] else nil
		end
	end
	-- the upper plaza round the park: they come along the ring path, not over the island bridges
	local function plazaPath(spot: Vector3): { Vector3 }
		local a = math.deg(math.atan2(spot.Z - c.Z, spot.X - c.X))
		local side = if (#slots % 2 == 0) then 1 else -1 -- half arrive clockwise, half the other way
		return { polar(ParkLife.PlazaRingR, a + side * 34), polar(ParkLife.PlazaRingR, a + side * 9), spot }
	end
	local assembly = workspace:FindFirstChild("CanalTownAssembly")
	local carts = assembly and assembly:FindFirstChild("FoodCarts")
	-- buy: one customer at the front of each food cart (the cart's LookVector points at the customer side)
	local cartFronts: { [string]: Vector3 } = {}
	for _, name in (if reduced then ParkLife.CartBuyersReduced else ParkLife.CartBuyers) do
		local cart = carts and carts:FindFirstChild(name)
		if cart and cart:IsA("Model") then
			local pivot = cart:GetPivot()
			local front = ground(pivot.Position + pivot.LookVector * 3.3 + Vector3.new(0, 1, 0))
			cartFronts[name] = front
			local s = add("buy", "cart:" .. name, facingPoint(front, pivot.Position), true)
			s.path = plazaPath(front)
		end
	end
	-- eat: diners at the karinderya tables; they pass the nearest cart on the way in, then sit and eat
	local plazaLife = assembly and assembly:FindFirstChild("PlazaLife")
	local karinderya = plazaLife and plazaLife:FindFirstChild("Karinderya")
	if karinderya then
		for i = 1, ParkLife.EatSeats do
			local seat = if reduced and i % 2 == 0 then nil else karinderya:FindFirstChild("EatSeat" .. i, true)
			local chair = seat and seat.Parent
			if chair and chair:IsA("Model") then
				local pivot = chair:GetPivot() -- bottom centre, -Z faces the table
				local stand = pivot * CFrame.new(0, 1.62, 0.1)
				local nearest, best = nil, math.huge
				for _, front in cartFronts do
					local d = (front - pivot.Position).Magnitude
					if d < best then
						nearest, best = front, d
					end
				end
				local s = add("eat", "eat:" .. i, stand, true)
				s.seat = seat :: Seat
				local path = plazaPath(stand.Position)
				s.path = { path[1], nearest or path[2], stand.Position }
			end
		end
	end
	-- read: the Chismis Board
	local board = park:FindFirstChild("ChismisBoard")
	if board and board:IsA("Model") then
		local pivot = board:GetPivot()
		local spot = ground((pivot * CFrame.new(0.8, 0, -3.2)).Position)
		add("read", "read:board", facingPoint(spot, pivot.Position), true)
	end
	-- photo: a poser in front of the tree, a friend taking the picture
	if not reduced then
		local poser = polar(ParkLife.PhotoR, ParkLife.PhotoDeg)
		local cam = polar(ParkLife.PhotoR + 4.5, ParkLife.PhotoDeg)
		local sp = add("photo", "photo:poser", facingPoint(poser, cam), true)
		local sc = add("photo", "photo:camera", facingPoint(cam, poser), true)
		sp.partner, sc.partner = sc, sp
	end
	-- play: the kids' tag loop
	for i, _ in ParkLife.Kids do
		local s = add("play", "play:" .. i, CFrame.new(polar(ParkLife.PlayRadius, 0)), false)
		s.orbitPhase = (i - 1) * 0.55
	end
	return true
end

-- ===== who is where this beat =====
type SlotCast = { [Slot]: Person? }
local castCache: { beat: number, cast: SlotCast } = { beat = -1, cast = {} }

local function castFor(beat: number): SlotCast
	if castCache.beat == beat then
		return castCache.cast
	end
	local rng = Random.new(SEED + beat * 7919)
	local fixed: { [string]: boolean } = {}
	for _, id in ParkLife.Kids do
		fixed[id] = true
	end
	for _, id in ParkLife.KioskStaff do
		fixed[id] = true
	end
	for _, id in ParkLife.Visitors do
		fixed[id] = true -- placed below, at their own spots
	end
	local pool = {}
	for _, id in Cast.Order do
		if not fixed[id] then
			table.insert(pool, id)
		end
	end
	-- shuffle the rotating slots, then hand the pool out in that order (no one is in two places in one beat)
	local order = table.clone(rotating)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local cast: SlotCast = {}
	local poolIndex = (beat * 5) % math.max(#pool, 1)
	local used = 0
	local empty: { [Slot]: boolean } = {}
	for _, s in order do
		if empty[s] == nil then
			local isEmpty = rng:NextNumber() < ParkLife.EmptyChance
			empty[s] = isEmpty
			if s.partner then
				empty[s.partner] = isEmpty -- pairs come and go together
			end
		end
	end
	for _, s in order do
		if not empty[s] then
			if used < #pool then
				cast[s] = castPerson(pool[(poolIndex + used) % #pool + 1])
				used += 1
			else
				cast[s] = extraPerson(rng, nil)
			end
		end
	end
	-- the Italian visitors: one chats with a Pinoy at the visitor chat spot, the other eats at the karinderya; they swap each beat
	local visitors = ParkLife.Visitors
	if #visitors > 0 then
		local chatId, eatId = `chat:{ParkLife.VisitorChatSpot}a`, `eat:{ParkLife.VisitorEatSeat}`
		for _, s in slots do
			local which = if s.id == chatId then 0 elseif s.id == eatId then 1 else nil
			if which ~= nil and cast[s] ~= nil then
				cast[s] = castPerson(visitors[(beat + which) % #visitors + 1])
			end
		end
	end
	local market = Hours.marketOpen()
	local carolersOut = workspace:GetAttribute("CarolersOut") ~= nil
	for _, s in slots do
		if s.kind == "staff" then
			local who = s.staffName
			cast[s] = if not market or who == nil then nil
				elseif Cast.People[who] then castPerson(who)
				else extraPerson(Random.new(SEED + #who), who)
		elseif s.kind == "play" then
			local kid = ParkLife.Kids[(s.orbitPhase or 0) > 0 and 2 or 1]
			cast[s] = if not market then nil elseif carolersOut then extraPerson(Random.new(SEED + beat + (s.orbitPhase or 0) * 10), nil)
				else castPerson(kid)
			if cast[s] and carolersOut then
				(cast[s] :: Person).scale = 0.85
			end
		elseif s.kind == "buy" and not market then
			cast[s] = nil
		end
	end
	castCache = { beat = beat, cast = cast }
	return cast
end

-- where a slot's person is at local beat time u: position, facing, state ("walk" / "act" / nil = away)
local function pathLength(path: { Vector3 }): number
	local len = 0
	for i = 1, #path - 1 do
		len += (path[i + 1] - path[i]).Magnitude
	end
	return len
end

local function alongPath(path: { Vector3 }, dist: number, reverse: boolean): (Vector3, Vector3)
	local pts = path
	if reverse then
		pts = table.create(#path)
		for i = #path, 1, -1 do
			table.insert(pts, path[i])
		end
	end
	for i = 1, #pts - 1 do
		local seg = pts[i + 1] - pts[i]
		local len = seg.Magnitude
		if dist <= len or i == #pts - 1 then
			local f = if len > 0 then math.clamp(dist / len, 0, 1) else 1
			return pts[i]:Lerp(pts[i + 1], f), seg
		end
		dist -= len
	end
	return pts[#pts], pts[#pts] - pts[#pts - 1]
end

local function orbitPoint(s: Slot, u: number): (Vector3, Vector3)
	local c = centre :: Vector3
	local a = (s.orbitPhase or 0) + u * ParkLife.PlaySpeed / ParkLife.PlayRadius
	local p = Vector3.new(c.X + math.cos(a) * ParkLife.PlayRadius, c.Y, c.Z + math.sin(a) * ParkLife.PlayRadius) -- the plaza is flat: no raycast per frame
	return p, Vector3.new(-math.sin(a), 0, math.cos(a))
end

local function stateAt(s: Slot, person: Person, u: number): (Vector3?, Vector3?, string?)
	if s.kind == "staff" then
		return s.stand.Position, s.stand.LookVector, "act"
	end
	local B = ParkLife.BeatSeconds
	local spot = s.stand.Position
	local path = s.path
	if s.kind == "play" then
		path = table.clone(s.path)
		path[#path] = (orbitPoint(s, 0))
	end
	local len = pathLength(path)
	local walk = len / person.walk
	local arrive = s.stagger + walk
	local leave = B - s.leaveStagger - walk
	if u < s.stagger or u >= B - s.leaveStagger or leave <= arrive then
		return nil, nil, nil
	end
	if u < arrive then
		local p, dir = alongPath(path, (u - s.stagger) * person.walk, false)
		return p, dir, "walk"
	end
	if u < leave then
		if s.kind == "play" then
			local p, dir = orbitPoint(s, u - arrive)
			return p, dir, "run"
		end
		return spot, s.stand.LookVector, "act"
	end
	local outPath = path
	if s.kind == "play" then
		outPath = table.clone(s.path)
		outPath[#outPath] = (orbitPoint(s, leave - arrive))
	end
	local p, dir = alongPath(outPath, (u - leave) * person.walk, true)
	return p, dir, "walk"
end

local lastDebug = 0

local ACT_ANIM = { sit = "sit", eat = "sit", chat = "idle", buy = "idle", photo = "idle", read = "idle", staff = "idle" }

-- ===== the pond (BayanPark.Pond, built by tools/studio/BuildPondLife.luau) =====
-- Koi swim slow laps round the moat (server clock, so everyone sees the same fish). If the Pond folder has a RippleImage
-- attribute, two copies of it drift over the water in opposite directions (the water looks alive without terrain).
local pond: { koi: { Model }, ripples: { Texture }, ready: boolean, lastScan: number } =
	{ koi = {}, ripples = {}, ready = false, lastScan = -math.huge }

-- the koi are streamed (Models stream in with the parts near them), so look again until they show up
local function scanKoi()
	pond.lastScan = os.clock()
	local town = workspace:FindFirstChild("CanalTownWow")
	local park = town and town:FindFirstChild("BayanPark")
	local pondFolder = park and park:FindFirstChild("Pond")
	local koiFolder = pondFolder and pondFolder:FindFirstChild("Koi")
	table.clear(pond.koi)
	for _, k in (koiFolder and koiFolder:GetChildren() or {}) do
		if k:IsA("Model") then
			table.insert(pond.koi, k)
		end
	end
	table.sort(pond.koi, function(a, b)
		return a.Name < b.Name
	end)
end

local function setupPond()
	pond.ready = true
	local town = workspace:FindFirstChild("CanalTownWow")
	local park = town and town:FindFirstChild("BayanPark")
	local pondFolder = park and park:FindFirstChild("Pond")
	scanKoi()
	local image = pondFolder and pondFolder:GetAttribute("RippleImage")
	local moat = town and town:FindFirstChild("Park") and town.Park:FindFirstChild("Moat")
	if type(image) == "string" and image ~= "" and moat and moat:IsA("BasePart") then
		-- the moat is a cylinder lying on its side: its flat top is the Right or Left face, whichever points up
		local face = if moat.CFrame.RightVector.Y > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		for i, tile in { 26, 17 } do -- big + faint reads as light on water; small + strong looked like cracked tiles
			local tex = Instance.new("Texture")
			tex.Name = "PondRipple" .. i
			tex.Texture = image
			tex.Face = face
			tex.StudsPerTileU, tex.StudsPerTileV = tile, tile
			tex.Transparency = if i == 1 then 0.8 else 0.88
			tex.Parent = moat
			table.insert(pond.ripples, tex)
		end
	end
end

updatePond = function(t: number, eye: Vector3)
	if not pond.ready then
		setupPond()
	end
	if #pond.koi < 5 and os.clock() - pond.lastScan > 3 then
		scanKoi()
		log(`pond: {#pond.koi} koi found`)
	end
	local c = centre :: Vector3
	for i, tex in pond.ripples do
		local s = if i == 1 then 0.6 else -0.45
		tex.OffsetStudsU = (t * s) % tex.StudsPerTileU
		tex.OffsetStudsV = (t * s * 0.7) % tex.StudsPerTileV
	end
	if (eye - c).Magnitude > ParkLife.AnimateWithin then
		return -- fish are too small to see from far away
	end
	for i, koi in pond.koi do
		local speed = 1.3 + (i % 3) * 0.35 -- studs per second
		local dirSign = if i % 2 == 0 then -1 else 1
		local r = 42.5 + math.sin(t * 0.11 + i * 1.7) * 3 -- drifts between the walls (37 .. 48)
		local a = i * 1.37 + dirSign * t * speed / 42.5
		local pos = Vector3.new(c.X + math.cos(a) * r, 18.04, c.Z + math.sin(a) * r)
		local ahead = Vector3.new(-math.sin(a), 0, math.cos(a)) * dirSign
		local wiggle = math.sin(t * 5 + i) * 0.16
		koi:PivotTo(CFrame.lookAt(pos, pos + ahead) * CFrame.Angles(0, wiggle, 0))
	end
end

local function update()
	local camera = workspace.CurrentCamera
	if camera == nil or centre == nil or folder == nil then
		return
	end
	local eye = camera.CFrame.Position
	local c = centre :: Vector3
	local d2park = (eye.X - c.X) ^ 2 + (eye.Z - c.Z) ^ 2
	local active = d2park <= ParkLife.ActiveWithin ^ 2
	local t = workspace:GetServerTimeNow()
	local B = ParkLife.BeatSeconds
	local beat = math.floor(t / B)
	local u = t - beat * B
	local cast = if active then castFor(beat) else {}
	if active then
		updatePond(t, eye)
	end
	local now = os.clock()
	local near2 = ParkLife.AnimateWithin ^ 2
	local bubble2 = ParkLife.BubbleRange ^ 2
	local bubblesOn = not reducedMode()
	if DEBUG and now - lastDebug > 60 then
		lastDebug = now
		local n, shown = 0, 0
		for _, s in slots do
			if cast[s] then
				n += 1
			end
			if s.body and s.body.shown then
				shown += 1
			end
		end
		log(`active {active}, beat {beat} u {math.floor(u)}, cast {n}/{#slots}, shown {shown}, park {math.floor(math.sqrt(d2park))} studs`)
	end
	for _, s in slots do
		local person = cast[s]
		local pos, dir, state = nil, nil, nil
		if person then
			pos, dir, state = stateAt(s, person, u)
		end
		local body = s.body
		if pos == nil or person == nil then
			if body and body.shown then
				body.shown = false
				play(body, nil)
				body.model.Parent = nil
			end
		else
			if body == nil or body.person.key ~= person.key then
				if body then
					body.model:Destroy()
				end
				body = makeBody(person)
				s.body = body
			end
			if body then
				if not body.shown then
					body.shown = true
					body.model.Parent = folder
					body.lastUpdate = 0
				end
				local d2 = (pos.X - eye.X) ^ 2 + (pos.Z - eye.Z) ^ 2
				local close = d2 <= near2
				if close or now - body.lastUpdate >= FAR_UPDATE then
					body.lastUpdate = now
					local flat = Vector3.new((dir :: Vector3).X, 0, (dir :: Vector3).Z)
					if flat.Magnitude < 0.01 then
						flat = s.stand.LookVector
					end
					local at: CFrame
					-- NPC bodies never touch a Seat (they are anchored, no collisions), so any Occupant is a real player
					local taken = state == "act" and s.seat ~= nil and s.seat.Occupant ~= nil
					if taken then
						if s.aside == nil then
							local side = ground((s.stand * (ASIDE[s.kind] or ASIDE.sit)).Position)
							s.aside = CFrame.lookAt(side, side + s.stand.LookVector)
						end
						local aside = s.aside :: CFrame
						at = aside + Vector3.new(0, body.rootOffset, 0)
					elseif state == "act" and (s.kind == "sit" or s.kind == "eat") then
						at = s.stand * CFrame.new(0, body.rootOffset * 0.55, 0)
					else
						local p = pos + Vector3.new(0, body.rootOffset, 0)
						at = CFrame.lookAt(p, p + flat.Unit)
					end
					body.model:PivotTo(at)
					play(body, if not close then nil elseif taken then "idle" elseif state == "act" then ACT_ANIM[s.kind] or "idle" else state)
					-- lines, emotes and the name tag only close up
					local talk = close and bubblesOn and d2 <= bubble2
					setTag(body, talk)
					local text = nil
					if talk and state ~= nil then
						-- each slot talks at its own moment (chat partners share one clock so they can take turns)
						local offset = #s.id * 3.7 + (if s.partner then 0 else s.index * 2.3)
						local k = math.floor((t + offset) / ParkLife.BubbleEvery)
						local inWindow = ((t + offset) % ParkLife.BubbleEvery) < ParkLife.BubbleFor
						local friend = s.partner and cast[s.partner]
						local convoLine: string? = nil
						if s.kind == "chat" and s.partner and friend and state == "act" and (isVisitor(person) or isVisitor(friend)) then
							-- a visitor + a Pinoy: play one of ParkLife.Convos in order (partners share k, so they stay in step)
							local convo = ParkLife.Convos[beat % #ParkLife.Convos + 1]
							local line = convo[k % #convo + 1]
							if (line[1] == "F") == isVisitor(person) then
								convoLine = line[2]
							else
								inWindow = false
							end
						elseif s.kind == "chat" and s.partner then
							-- partners take turns: one talks on even windows, the other on odd ones
							local first = s.id < s.partner.id
							inWindow = inWindow and ((k % 2 == 0) == first)
						end
						if inWindow and convoLine then
							text = convoLine
							if k % 4 == 1 then
								emote(body, "laugh")
							end
						elseif inWindow then
							local kind = if s.kind == "staff" then "vendorCall" elseif state == "act" or state == "run" then s.kind else nil
							if taken then
								text = SEAT_TAKEN_LINES[(k + s.index) % #SEAT_TAKEN_LINES + 1]
							elseif kind then
								text = if kind == "vendorCall" then lineFor(nil, kind, k + #s.id, nil)
									else lineFor(person, kind, k, friend and friend.name)
							end
							if state == "act" and (s.kind == "photo" or s.kind == "chat") and k % 3 == 0 then
								emote(body, if s.kind == "photo" then (if s.id:find("camera") then "point" else "cheer") else "laugh")
							end
						end
					end
					setBubble(body, text)
				end
			end
		end
	end
end

local function start()
	if not NpcKit.LoadLooks() then
		warn("[ParkLifeController] no looks in ReplicatedStorage.Assets.Townsfolk")
		return
	end
	-- the park's folders replicate right away (only parts stream), so this normally succeeds at once
	local tries = 0
	while not buildSlots() do
		tries += 1
		if tries > 30 then
			warn("[ParkLifeController] no Bayan park in the map: park life is off")
			return
		end
		task.wait(1)
	end
	folder = Instance.new("Folder")
	folder.Name = "ParkLife"
	folder.Parent = workspace
	RunService.Heartbeat:Connect(update)
	log(`{#slots} slots ({#rotating} rotating), {#entrances} entrances, {#Cast.Order} cast, beat {ParkLife.BeatSeconds}s`)
end

function ParkLifeController.Init(_controllers) end

function ParkLifeController.Start()
	task.spawn(start)
end

return ParkLifeController
