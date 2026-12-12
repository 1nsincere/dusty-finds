-- RideController.luau (StarterPlayerScripts.Client.Controllers.RideController)
-- Purpose: the ride passes (Roller Skates / Skateboard / Hoverboard, Config/Monetization kind "Ride").
--   * Me: the ride gear in the hotbar (GearService), the Q key or My Perks hops on / off my ride (the HUD tile is hidden,
--     SHOW_HUD_TILE). The server checks the pass (RequestSetRide) and sets my
--     DF_Ride attribute; while it is set I move at the ride's speed, a little raised so I stand on it. Board and Hover also
--     hold a still stance instead of walking. Seated, restoring or a scripted camera: I step off by myself.
--   * Everyone: draws each player's ride (skates on the feet, a board or hoverboard under them, the trail) from DF_Ride,
--     poses the rider with a procedural animation that matches the ride (see "Ride animations" below) and plays its 3D
--     rolling / hum loop, louder with speed.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Monetization (ride passes), Shared.Remotes (RequestSetRide),
-- Shared.Config.Sounds (RIDES loops), ReplicatedStorage.Assets.Rides (Blender models, optional), ClientState (entitlements, settings.reduceEffects), HudSkinController (HUD tile),
-- HudKit (active outline), SoundService.DF_sfx (made by SoundController: the Settings sfx switch mutes ride sounds too).
-- Speed is client-side like Sprint (a player's own walk speed is theirs in Roblox); docs/11 §2 lists this as the rule 1 exception.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Sounds = require(Shared:WaitForChild("Config"):WaitForChild("Sounds"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local RideController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local WALK = 16
local IDLE_FALLBACK = "rbxassetid://507766388" -- Roblox default R15 idle: the "standing on a board" stance
local VISUAL_NAME = "DF_RideVisual"
-- The HUD Ride tile is hidden since the rides became hotbar gears (GearService, 2026-12-12, user: "3 hide"): the gear slot does
-- the same job. Q still toggles your ride, and My Perks still picks one. Set true to bring the tile back.
local SHOW_HUD_TILE = false

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local RIDES: { [string]: any } = {} -- pass id -> pass (only kind "Ride")
local ORDER: { string } = {} -- ride ids, slowest first
local preferred: string? = nil -- the ride the HUD tile uses (My Perks sets it); nil = my fastest
local button: GuiButton? = nil
local lastAsk = 0

-- my mounted state (what I changed on my own humanoid, so I can undo exactly that)
local mounted: { ride: string, humanoid: Humanoid, baseHip: number, track: AnimationTrack? }? = nil

local function log(...)
	if DEBUG then
		print("[RideController]", ...)
	end
end

for _, pass in Monetization.PASSES do
	if pass.kind == "Ride" and pass.ride then
		RIDES[pass.id] = pass
		table.insert(ORDER, pass.id)
	end
end
table.sort(ORDER, function(a, b)
	return RIDES[a].ride.speed < RIDES[b].ride.speed
end)

local function owned(): { string }
	local entitlements = ClientState.Get("entitlements")
	local out = {}
	for _, id in ORDER do
		if type(entitlements) == "table" and entitlements[id] == true then
			table.insert(out, id)
		end
	end
	return out
end

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

-- ===== Drawing a ride (every player, from DF_Ride) =====

local function sfxGroup(): SoundGroup?
	return game:GetService("SoundService"):FindFirstChild("DF_sfx") :: SoundGroup?
end

-- A one-shot ride sound (Config/Sounds.RIDES jump / land / mount / dismount) on `at`, cut after cfg.length with a short fade.
-- Parented to the HumanoidRootPart, so a dismount sound still plays after the board is removed.
local function oneShot(at: BasePart?, cfg: any, loudness: number?)
	if not (at and cfg) then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "RideOneShot"
	s.SoundId = "rbxassetid://" .. cfg.id
	s.Volume = cfg.volume * (loudness or 1)
	s.PlaybackSpeed = cfg.pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMaxDistance = 70
	s.SoundGroup = sfxGroup()
	s.TimePosition = cfg.start or 0
	s.Parent = at
	s:Play()
	local length = (cfg.length or 2) / (cfg.pitch or 1)
	local fade = math.min(0.12, length * 0.4)
	task.delay(length - fade, function()
		if s.Parent then
			game:GetService("TweenService"):Create(s, TweenInfo.new(fade), { Volume = 0 }):Play()
		end
	end)
	task.delay(length + 0.05, function()
		s:Destroy()
	end)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = false, false, false, false
	p.Massless = true
	p.CastShadow = true
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

-- A ribbon trail between two attachments on `holder` (local offsets), in the ride's two colours.
local function trail(holder: BasePart, a: Vector3, b: Vector3, colors: { Color3 })
	local a0 = Instance.new("Attachment")
	a0.Position = a
	a0.Parent = holder
	local a1 = Instance.new("Attachment")
	a1.Position = b
	a1.Parent = holder
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a0, a1
	t.Color = ColorSequence.new(colors[1], colors[2] or colors[1])
	-- long and bright (2026-12-05: Sean asked for longer, brighter trails): solid near the ride, fading only in its last third,
	-- glowing (LightEmission 1 + Brightness 1.4) and tapering to a point so the long ribbon still looks light
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) })
	t.Lifetime = 1.3
	t.MinLength = 0.05
	t.LightEmission = 1
	t.Brightness = 1.4 -- above ~1.5 the colours wash out to white in daylight
	t.FaceCamera = false
	t.Parent = holder
end

-- How far below the root the feet are (not counting my ride lift).
local function feetDrop(humanoid: Humanoid, root: BasePart, hip: number): number
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		return root.Size.Y / 2 + 2
	end
	return hip + root.Size.Y / 2
end

-- ===== Blender models (tools/blender/rides.py, set up in Studio by tools/studio/SetupRides.luau) =====
-- ReplicatedStorage.Assets.Rides.Board / Hover / Skate: a Model whose PrimaryPart is an invisible anchor ("Deck" / "Plate")
-- lying where the soles go, with the meshes around it. If a template is missing (not imported yet) the block-built ride below
-- is drawn instead, so the game never breaks. Parts named here are recoloured from the ride's two trail colours.
local TEMPLATE = { Board = "Board", Hover = "Hover", Skates = "Skate" }
local TRAIL_COLOUR = { Wheel = 1, StripeA = 1, StripeB = 2, GlowRail = 2, GlowFin = 2, GlowPad = 1, Toe = 2 }

local function template(style: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rides = assets and assets:FindFirstChild("Rides")
	local t = rides and rides:FindFirstChild(TEMPLATE[style] or "")
	return if t and t:IsA("Model") and t.PrimaryPart then t else nil
end

-- Clone a template into `model` with its anchor at `anchorCf` (scaled by `scale`), every mesh welded to the anchor.
local function placeTemplate(model: Model, tpl: Model, anchorCf: CFrame, ride: any, scale: number): BasePart
	local clone = tpl:Clone()
	if scale ~= 1 then
		clone:ScaleTo(scale)
	end
	local anchor = clone.PrimaryPart :: BasePart
	local base = anchor.CFrame
	for _, p in clone:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = anchorCf * base:ToObjectSpace(p.CFrame)
			p.Anchored = false
			local i = TRAIL_COLOUR[p.Name]
			if i then
				p.Color = ride.trail[i] or ride.trail[1]
			end
		end
	end
	for _, p in clone:GetChildren() do
		p.Parent = model
		if p ~= anchor and p:IsA("BasePart") then
			weld(anchor, p)
		end
	end
	clone:Destroy()
	return anchor
end

-- The skate boot is modelled for a 1-stud-wide foot. Scale it to the avatar's foot, but never below 85% (small-footed
-- avatars would hide tiny skates under their trousers; chunky skates look right anyway).
local function skateScale(foot: BasePart, tpl: Model): number
	return math.clamp(foot.Size.X * 1.05 / tpl.PrimaryPart.Size.X, 0.85, 2.5)
end

-- How high my skates lift me (the sole sits on the template anchor's top), so the wheels touch the ground whatever the
-- scale. nil = no Blender skates (the config lift is used).
local function skateLift(character: Model): number?
	local tpl = template("Skates")
	local foot = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg")
	if not (tpl and foot and foot:IsA("BasePart")) then
		return nil
	end
	local anchor = tpl.PrimaryPart :: BasePart
	return (anchor.Position.Y + anchor.Size.Y / 2) * skateScale(foot, tpl)
end

local function buildSkates(model: Model, character: Model, ride: any)
	local tpl = template("Skates")
	if tpl then
		for _, footName in { { "LeftFoot", "Left Leg" }, { "RightFoot", "Right Leg" } } do
			local foot = character:FindFirstChild(footName[1]) or character:FindFirstChild(footName[2])
			if foot and foot:IsA("BasePart") then
				local scale = skateScale(foot, tpl)
				local sole = foot.CFrame * CFrame.new(0, -foot.Size.Y / 2, 0)
				local plate = placeTemplate(model, tpl, sole * CFrame.new(0, -tpl.PrimaryPart.Size.Y * scale / 2, -0.05), ride, scale)
				weld(foot, plate)
				if not reduceEffects() then
					trail(plate, Vector3.new(-0.25, -0.2, plate.Size.Z / 2), Vector3.new(0.25, -0.2, plate.Size.Z / 2), ride.trail)
				end
			end
		end
		return
	end
	local wood = Color3.fromRGB(255, 245, 230)
	local wheel = ride.trail[1]
	for _, footName in { { "LeftFoot", "Left Leg" }, { "RightFoot", "Right Leg" } } do
		local foot = character:FindFirstChild(footName[1]) or character:FindFirstChild(footName[2])
		if foot and foot:IsA("BasePart") then
			local sole = foot.CFrame * CFrame.new(0, -foot.Size.Y / 2, 0)
			local plate = part(model, "Plate", Vector3.new(foot.Size.X * 1.05, 0.12, math.max(foot.Size.Z * 1.25, 1)), sole * CFrame.new(0, -0.06, -0.05), wood)
			weld(foot, plate)
			for _, z in { -1, 1 } do
				for _, x in { -1, 1 } do
					local w = part(model, "Wheel", Vector3.new(0.12, 0.24, 0.24),
						plate.CFrame * CFrame.new(x * (plate.Size.X / 2 - 0.08), -0.16, z * (plate.Size.Z / 2 - 0.15)),
						wheel, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
					weld(plate, w)
				end
			end
			if not reduceEffects() then
				trail(plate, Vector3.new(-0.25, -0.2, plate.Size.Z / 2), Vector3.new(0.25, -0.2, plate.Size.Z / 2), ride.trail)
			end
		end
	end
end

local function buildBoard(model: Model, root: BasePart, drop: number, ride: any, hover: boolean)
	local length, width, thick = 3.6, 1.15, 0.16
	local deckColor = if hover then Color3.fromRGB(40, 34, 60) else Color3.fromRGB(196, 140, 84)
	-- the deck's top touches the soles; the rider is lifted by ride.lift so wheels / the glow fill the gap to the ground
	local deckCf = root.CFrame * CFrame.new(0, -drop - thick / 2, 0)
	local tpl = template(if hover then "Hover" else "Board")
	local deck
	if tpl then
		-- the Blender board: its invisible Deck anchor goes where the block deck went; the meshes hang off it
		length, width, thick = tpl.PrimaryPart.Size.Z, tpl.PrimaryPart.Size.X, tpl.PrimaryPart.Size.Y
		deckCf = root.CFrame * CFrame.new(0, -drop - thick / 2, 0)
		deck = placeTemplate(model, tpl, deckCf, ride, 1)
	else
		deck = part(model, "Deck", Vector3.new(width, thick, length), deckCf, deckColor, if hover then Enum.Material.SmoothPlastic else Enum.Material.Wood)
	end
	-- a Weld (not a WeldConstraint) so the animation can tilt the board into turns and bob the hoverboard (DeckWeld.C0)
	local deckWeld = Instance.new("Weld")
	deckWeld.Name = "DeckWeld"
	deckWeld.Part0, deckWeld.Part1 = root, deck
	deckWeld.C0 = root.CFrame:ToObjectSpace(deckCf)
	deckWeld.Parent = deck
	deck:SetAttribute("BaseC0", deckWeld.C0)
	if tpl then
		local pad = model:FindFirstChild("GlowPad")
		if hover and pad then
			local light = Instance.new("SpotLight") -- shines down: a glow pool on the street under the board
			light.Color = ride.trail[1]
			light.Range = 8
			light.Brightness = 3
			light.Angle = 120
			light.Face = Enum.NormalId.Bottom
			light.Parent = pad
		end
		if not reduceEffects() then
			local y = if hover then -thick / 2 - 0.15 else -thick / 2
			trail(deck, Vector3.new(-width / 2 + 0.1, y, length / 2), Vector3.new(width / 2 - 0.1, y, length / 2), ride.trail)
		end
		return
	end
	-- kicktails: the ends tip up a little
	for _, dir in { -1, 1 } do
		local tail = part(model, "Tail", Vector3.new(width, thick, 0.55),
			deckCf * CFrame.new(0, 0.07, dir * (length / 2 + 0.22)) * CFrame.Angles(math.rad(dir * -18), 0, 0), deckColor, deck.Material)
		weld(deck, tail)
	end
	if hover then
		-- glowing rails along both sides and a soft light underneath
		for _, x in { -1, 1 } do
			local rail = part(model, "Rail", Vector3.new(0.1, 0.1, length * 0.92), deckCf * CFrame.new(x * (width / 2 + 0.02), 0, 0), ride.trail[2], Enum.Material.Neon)
			weld(deck, rail)
		end
		local pad = part(model, "Thruster", Vector3.new(width * 0.7, 0.06, length * 0.6), deckCf * CFrame.new(0, -thick / 2 - 0.04, 0), ride.trail[1], Enum.Material.Neon)
		pad.Transparency = 0.25
		weld(deck, pad)
		-- two little tail fins
		for _, x in { -1, 1 } do
			local fin = part(model, "Fin", Vector3.new(0.08, 0.32, 0.5),
				deckCf * CFrame.new(x * (width / 2 - 0.12), thick / 2 + 0.14, length / 2 - 0.25) * CFrame.Angles(math.rad(-20), 0, 0), ride.trail[2], Enum.Material.Neon)
			weld(deck, fin)
		end
		local light = Instance.new("SpotLight") -- shines down: a glow pool on the street under the board
		light.Color = ride.trail[1]
		light.Range = 8
		light.Brightness = 3
		light.Angle = 120
		light.Face = Enum.NormalId.Bottom
		light.Parent = pad
	else
		local grip = part(model, "Grip", Vector3.new(width * 0.92, 0.02, length * 0.92), deckCf * CFrame.new(0, thick / 2 + 0.01, 0), Color3.fromRGB(45, 40, 38))
		weld(deck, grip)
		-- the board's painted underside: two stripes in the trail colours
		for i, c in ride.trail do
			local stripe = part(model, "Stripe", Vector3.new(width * 0.9, 0.02, 0.35), deckCf * CFrame.new(0, -thick / 2 - 0.01, (i - 1.5) * 0.5), c)
			weld(deck, stripe)
		end
		for _, z in { -1.15, 1.15 } do
			local truck = part(model, "Truck", Vector3.new(width * 0.8, 0.12, 0.22), deckCf * CFrame.new(0, -thick / 2 - 0.06, z), Color3.fromRGB(170, 170, 180), Enum.Material.Metal)
			weld(deck, truck)
			for _, x in { -1, 1 } do
				local w = part(model, "Wheel", Vector3.new(0.18, 0.32, 0.32), deckCf * CFrame.new(x * (width / 2 - 0.08), -thick / 2 - 0.22, z),
					ride.trail[1], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				weld(deck, w)
			end
		end
	end
	if not reduceEffects() then
		local y = if hover then -thick / 2 - 0.1 else -thick / 2
		trail(deck, Vector3.new(-width / 2 + 0.1, y, length / 2), Vector3.new(width / 2 - 0.1, y, length / 2), ride.trail)
	end
end

local function clearVisual(character: Model?)
	local old = character and character:FindFirstChild(VISUAL_NAME)
	if old then
		old:Destroy()
	end
end

local function drawRide(who: Player)
	local character = who.Character
	if not character then
		return
	end
	clearVisual(character)
	local ride = RIDES[who:GetAttribute("DF_Ride") or ""]
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (ride and humanoid and root and root:IsA("BasePart")) then
		return
	end
	local model = Instance.new("Model")
	model.Name = VISUAL_NAME
	-- my own HipHeight is raised while riding: measure from the hip I had before (others' raise never reaches me)
	local hip = if who == player and mounted then mounted.baseHip else humanoid.HipHeight
	if ride.ride.style == "Skates" then
		buildSkates(model, character, ride.ride)
	else
		buildBoard(model, root, feetDrop(humanoid, root, hip), ride.ride, ride.ride.style == "Hover")
	end
	-- the rolling / hum loop (3D, on the board or the first skate), plus the hoverboard's deep hum layer; the animation loop
	-- sets their volume from the speed
	local cfg = Sounds.RIDES[ride.ride.style]
	local holder = model:FindFirstChild("Deck") or model:FindFirstChild("Plate")
	if cfg and holder then
		for name, loop in { RideSound = cfg, RideLayer = cfg.layer } do
			local s = Instance.new("Sound")
			s.Name = name
			s.SoundId = "rbxassetid://" .. loop.id
			s.Looped = true
			s.Volume = 0
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMaxDistance = 70
			s.SoundGroup = sfxGroup()
			s.TimePosition = loop.start or 0
			s.Parent = holder
			s:Play()
		end
	end
	model.Parent = character
end

-- ===== Ride animations (procedural: no animation assets) =====
-- Roblox applies the character's animations, then fires RunService.Stepped; setting each joint's Transform there
-- overrides the walk / run for that frame. Every client does this for every rider near its camera, from the rider's real
-- speed and turning, so everyone sees the same moves. R15 only (an R6 rider keeps the still stance track instead).
-- A joint is a Motor6D on classic rigs or an AnimationConstraint on Roblox's physics-based avatars (this place uses those);
-- both have the same Transform property, so the code treats them alike.
--   Board: sideways surf stance, knees bent, arms out for balance; kick-pushes with the back foot while speeding up;
--          leans and tilts the board into turns.
--   Hover: taller stance, arms wide, rider and board bob together, deeper carve tilt, a forward lean with speed.
--   Skates: a real skating stride: the pushing leg sweeps out to the side and back and straightens (toe out), then lifts and
--          swings back under the body while the other leg pushes; the body sits low on the bent support leg and shifts
--          over it, arms swing across the chest opposite the push. Slow = a relaxed glide.
--   Jumps (all rides): in the air the rider tucks the knees up and lifts the arms; the board / hoverboard rises with the
--          feet and tips its nose up while rising. Takeoff and landing play a sound (Config/Sounds.RIDES jump / land).
-- Angles are degrees in each joint's own frame (R15: X = pitch, + swings a limb forward; Y = yaw; Z = roll, + swings a
-- right limb outward). After a ride ends, the joints are reset once so the Animator takes over cleanly.

local ANIMATE_STUDS = 200
local JOINTS = {
	root = { "LowerTorso", "Root" }, waist = { "UpperTorso", "Waist" }, neck = { "Head", "Neck" },
	lShoulder = { "LeftUpperArm", "LeftShoulder" }, rShoulder = { "RightUpperArm", "RightShoulder" },
	lElbow = { "LeftLowerArm", "LeftElbow" }, rElbow = { "RightLowerArm", "RightElbow" },
	lHip = { "LeftUpperLeg", "LeftHip" }, rHip = { "RightUpperLeg", "RightHip" },
	lKnee = { "LeftLowerLeg", "LeftKnee" }, rKnee = { "RightLowerLeg", "RightKnee" },
	lAnkle = { "LeftFoot", "LeftAnkle" }, rAnkle = { "RightFoot", "RightAnkle" },
}

type Rider = {
	character: Model,
	motors: { [string]: any }, -- Motor6D or AnimationConstraint
	current: { [string]: CFrame },
	thigh: number, shin: number,
	phase: number, push: number, lean: number, speed: number,
	lastLook: Vector3?, clock: number,
	air: number, -- 0 on the ground .. 1 in the air (smoothed)
	airborne: boolean, airSince: number, rise: number, -- rise: vertical speed (+ = going up), for the board's nose
	params: RaycastParams,
}
local riders: { [Player]: Rider } = {}

local function rad(deg: number): number
	return math.rad(deg)
end

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

-- How much a leg shortens with the hip swung forward `hip` and the knee bent `knee` (degrees): the body drops this much
-- so the feet stay on the board / skates.
local function legDrop(r: Rider, hip: number, knee: number): number
	return r.thigh + r.shin - (r.thigh * math.cos(rad(hip)) + r.shin * math.cos(rad(hip - knee)))
end

-- A leg pose: hip pitch / roll, knee bend; the ankle keeps the foot flat.
local function leg(hipX: number, hipZ: number, knee: number): (CFrame, CFrame, CFrame)
	return rot(hipX, 0, hipZ), rot(-knee, 0, 0), rot(knee - hipX, 0, -hipZ * 0.8)
end

local function newRider(character: Model): Rider?
	local motors = {}
	for key, path in JOINTS do
		local p = character:FindFirstChild(path[1])
		local m = p and p:FindFirstChild(path[2])
		if not (m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint"))) then
			return nil -- not an R15 rig
		end
		motors[key] = m
	end
	local upper = character:FindFirstChild("LeftUpperLeg") :: BasePart
	local lower = character:FindFirstChild("LeftLowerLeg") :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = false
	return {
		character = character, motors = motors, current = {},
		thigh = upper.Size.Y * 0.9, shin = lower.Size.Y * 0.9,
		phase = 0, push = 0, lean = 0, speed = 0, lastLook = nil, clock = math.random() * 10,
		air = 0, airborne = false, airSince = 0, rise = 0, params = params,
	}
end

local function releaseRider(r: Rider)
	for _, m in r.motors do
		if m.Parent then
			m.Transform = CFrame.identity
		end
	end
end

-- The target pose for one frame. Returns { joint = CFrame }, plus the board's tilt / bob (for DeckWeld).
local function targetPose(r: Rider, style: string, maxSpeed: number, dt: number): ({ [string]: CFrame }, CFrame)
	local t = r.clock
	local moving = math.clamp(r.speed / maxSpeed, 0, 1)
	local lean = r.lean -- + = turning right
	local pose = {}
	local board = CFrame.identity
	local air = r.air
	if style == "Skates" then
		-- one full left + right stride cycle per ~20 studs travelled; amp = how much stride (0 = a relaxed glide)
		r.phase = (r.phase + dt * r.speed / 20 * math.pi * 2) % (math.pi * 2)
		local amp = math.clamp(moving * 1.5, 0, 1) * (1 - air)
		local s = math.sin(r.phase) -- + while the left leg pushes (the right one carries the body)
		local pitch = -(8 + 14 * moving) * (1 - air * 0.6) -- the body leans forward from the hips
		-- one leg at cycle position u (0..1): first half = the push (sweeps out + back, straightens, toe out),
		-- second half = recovery (lifts and swings back under the body, then carries the weight, deeply bent)
		local function skateLeg(u: number): (number, number, number, number)
			local ext, lift
			if u < 0.5 then
				local k = u / 0.5
				ext, lift = k * k * (3 - 2 * k), 0 -- smoothstep: slow start, strong finish
			else
				local k = (u - 0.5) / 0.5
				local back = math.clamp(k / 0.35, 0, 1)
				ext, lift = 1 - back, math.sin(back * math.pi)
			end
			-- stride (support -> fully pushed) vs glide, mixed by amp; then the tuck in the air
			local hipX = 34 + (-18 - 34) * ext + 16 * lift
			local hipZ = 4 + 26 * ext
			local knee = 72 + (12 - 72) * ext + 40 * lift
			local toe = 14 * ext
			hipX = (16 + (hipX - 16) * amp) * (1 - air) + 44 * air
			hipZ = (5 + (hipZ - 5) * amp) * (1 - air) + 8 * air
			knee = (34 + (knee - 34) * amp) * (1 - air) + 92 * air
			return hipX, hipZ, knee, toe * amp
		end
		local uL = r.phase / (math.pi * 2)
		local lX, lZ, lK, lToe = skateLeg(uL)
		local rX, rZ, rK, rToe = skateLeg((uL + 0.5) % 1)
		-- the body rests on whichever foot reaches lowest (a sideways leg reaches less far down)
		local function reach(hipX: number, hipZ: number, knee: number): number
			return (r.thigh * math.cos(rad(hipX)) + r.shin * math.cos(rad(hipX - knee))) * math.cos(rad(hipZ))
		end
		local ground = math.max(reach(lX, lZ, lK), reach(rX, rZ, rK))
		-- in the air the body keeps a glide height and the tucked feet simply rise
		local drop = (r.thigh + r.shin - ground) * (1 - air) + legDrop(r, 16, 34) * air
		local shift = 0.22 * s * amp -- over the support leg (+X = right)
		local yaw = -6 * s * amp
		pose.root = CFrame.new(shift, -drop, 0) * rot(pitch, yaw, -lean * 14 - 6 * s * amp)
		local waistX, waistY = -6 - 6 * moving, 12 * s * amp
		pose.waist = rot(waistX, waistY, 0)
		pose.neck = rot(-(pitch + waistX) * 0.85, -(yaw + waistY), 0)
		-- legs stay at their world angle while the body leans (hip angle minus the lean); feet stay flat
		local function skateLegPose(hipX: number, hipZ: number, knee: number, toe: number, side: number): (CFrame, CFrame, CFrame)
			return rot(hipX - pitch, -toe * side, hipZ * side), rot(-knee, 0, 0), rot(knee - hipX, 0, -hipZ * side * 0.8)
		end
		pose.lHip, pose.lKnee, pose.lAnkle = skateLegPose(lX, lZ, lK, lToe, -1)
		pose.rHip, pose.rKnee, pose.rAnkle = skateLegPose(rX, rZ, rK, rToe, 1)
		-- arms: the arm opposite the pushing leg swings forward across the chest, the other one back; up and out in the air
		local swing = 50 * amp
		pose.lShoulder = rot(-swing * s + 30 * air, 0, -(10 + 50 * air) + 22 * math.max(-s, 0) * amp)
		pose.rShoulder = rot(swing * s + 30 * air, 0, 10 + 50 * air - 22 * math.max(s, 0) * amp)
		pose.lElbow = rot(28 + 14 * math.abs(s) * amp, 0, 0)
		pose.rElbow = rot(28 + 14 * math.abs(s) * amp, 0, 0)
	else
		local hover = style == "Hover"
		-- sideways stance: the body turns 75° on the board; the head looks where the board goes
		local yaw = 75
		local crouch = if hover then 14 else 22
		local bob = if hover then 0.12 * math.sin(t * 2.4) else 0.025 * math.sin(t * 9) * moving
		-- the back (left) foot kick-pushes while the board is still picking up speed (skateboard only, on the ground)
		local wantPush = not hover and r.speed > 1 and moving < 0.85 and air < 0.05
		r.push = if wantPush then (r.push + dt * 1.5) % 1 else math.max(r.push - dt * 2, 0)
		local p = if wantPush then math.sin(r.push * math.pi * 2) else 0
		local kickZ = -(10 + 26 * math.max(p, 0)) -- sweeps along the board (body X) and back
		local kickLift = if wantPush then 20 * math.max(-p, 0) else 0 -- knee lifts on the way back
		local frontKnee = crouch * 2 + (if wantPush then 18 else 0)
		local drop = legDrop(r, crouch, frontKnee) - bob
		-- in the air: knees tuck up (the body stays, so the feet and the board rise with them)
		local tuck = crouch + (44 - crouch) * air
		local backHip, backKnee = tuck + kickLift, tuck * 2 + kickLift * 1.5
		local frontHip, frontKneeNow = tuck, frontKnee + (88 - frontKnee) * air
		local feetUp = math.max(legDrop(r, frontHip, frontKneeNow) - legDrop(r, crouch, frontKnee), 0)
		local carve = lean * (if hover then 22 else 16)
		pose.root = CFrame.new(0, -drop, 0) * rot(0, 0, -carve) * rot(0, yaw, 0) * rot(if hover then -6 * moving else 0, 0, 0)
		pose.waist = rot(-6 - 8 * air, -10, 0)
		pose.neck = rot(6 + 6 * air, -(yaw - 15), 0)
		pose.lHip, pose.lKnee, pose.lAnkle = leg(backHip, kickZ, backKnee)
		pose.rHip, pose.rKnee, pose.rAnkle = leg(frontHip, 12, frontKneeNow)
		local arms = (if hover then 58 else 40) + 25 * air
		local wave = 6 * math.sin(t * 1.7)
		pose.lShoulder = rot(10 + 20 * air, 0, -(arms + wave + carve * 0.6))
		pose.rShoulder = rot(-5 + 20 * air, 0, arms - wave + carve * 0.6)
		pose.lElbow = rot(18, 0, 0)
		pose.rElbow = rot(18, 0, 0)
		-- the nose tips up while rising and levels out coming down
		local nose = 14 * air * math.clamp(r.rise / 30, -0.3, 1)
		board = CFrame.new(0, (if hover then bob else 0) + feetUp, 0) * rot(nose, 0, -carve * 0.7)
	end
	return pose, board
end

local function animate(dt: number)
	local camera = workspace.CurrentCamera
	local alpha = 1 - math.exp(-dt * 14)
	for who, r in riders do
		local ride = RIDES[who:GetAttribute("DF_Ride") or ""]
		local character = who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local far = root and camera and (root.Position - camera.CFrame.Position).Magnitude > ANIMATE_STUDS
		if not ride or character ~= r.character or not root or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
			releaseRider(r)
			riders[who] = nil
		elseif not far then
			r.clock += dt
			local v = root.AssemblyLinearVelocity
			local speed = Vector2.new(v.X, v.Z).Magnitude
			r.speed += (speed - r.speed) * math.min(dt * 6, 1)
			-- turning: how fast the facing direction swings (radians / second), signed: + = turning right
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local turn = 0
			if r.lastLook and look.Magnitude > 0.01 and dt > 0 then
				local a, b = r.lastLook.Unit, look.Unit
				turn = math.atan2(a:Cross(b).Y, a:Dot(b)) / dt * -1
			end
			r.lastLook = look
			local wantLean = math.clamp(turn * 0.5 * math.clamp(r.speed / 10, 0, 1), -1, 1) -- full lean at ~2 rad/s of turning
			r.lean += (wantLean - r.lean) * math.min(dt * 5, 1) * (1 - r.air) -- no new carving in the air
			-- in the air? a short ray down from the root (Humanoid states are not reliable for other players' characters).
			-- My own HipHeight already includes the ride lift; for others I add it (their HipHeight change stays on their client).
			local cfg = Sounds.RIDES[ride.ride.style]
			local hip = humanoid.HipHeight + (if who == player then 0 else ride.ride.lift)
			local reachDown = root.Size.Y / 2 + hip + 1
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -(reachDown + 4), 0), r.params)
			local grounded = hit ~= nil and hit.Distance <= reachDown
			r.rise = v.Y
			if not grounded and not r.airborne and v.Y > 6 then
				r.airborne, r.airSince = true, r.clock -- takeoff
				oneShot(root, cfg and cfg.jump)
			elseif not grounded and not r.airborne and v.Y < -12 then
				r.airborne, r.airSince = true, r.clock -- rolled off a ledge
			elseif grounded and r.airborne then
				r.airborne = false
				if r.clock - r.airSince > 0.25 then -- skip tiny hops over a kerb
					oneShot(root, cfg and cfg.land, math.clamp(-v.Y / 40 + 0.6, 0.6, 1.2))
				end
			end
			r.air += ((if r.airborne then 1 else 0) - r.air) * math.min(dt * (if r.airborne then 10 else 14), 1)
			local pose, board = targetPose(r, ride.ride.style, ride.ride.speed, dt)
			for key, cf in pose do
				local now = (r.current[key] or CFrame.identity):Lerp(cf, alpha)
				r.current[key] = now
				r.motors[key].Transform = now
			end
			local visual = character:FindFirstChild(VISUAL_NAME)
			local deck = visual and visual:FindFirstChild("Deck")
			local deckWeld = deck and deck:FindFirstChild("DeckWeld") :: Weld?
			local base = deck and deck:GetAttribute("BaseC0")
			if deckWeld and typeof(base) == "CFrame" then
				deckWeld.C0 = base * board
			end
			-- loops: louder and higher with speed; wheels go quiet in the air (the hover hum keeps going)
			local m = math.clamp(r.speed / ride.ride.speed, 0, 1)
			for name, loop in { RideSound = cfg, RideLayer = cfg and cfg.layer } do
				local sound = visual and visual:FindFirstChild(name, true) :: Sound?
				if sound and loop then
					local wheels = if loop.idle then 1 else 1 - r.air
					sound.Volume = loop.volume * math.max(m, loop.idle or 0) * wheels
					sound.PlaybackSpeed = loop.pitch[1] + (loop.pitch[2] - loop.pitch[1]) * m
				end
			end
		end
	end
	-- pick up new riders (cheap: a handful of players)
	for _, who in Players:GetPlayers() do
		if riders[who] == nil and who.Character and RIDES[who:GetAttribute("DF_Ride") or ""] then
			local r = newRider(who.Character)
			if r then
				riders[who] = r
			end
		end
	end
end

local function watchPlayer(who: Player)
	local was = who:GetAttribute("DF_Ride")
	who:GetAttributeChangedSignal("DF_Ride"):Connect(function()
		local now = who:GetAttribute("DF_Ride")
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local old, new = RIDES[was or ""], RIDES[now or ""]
		if old and old ~= new then
			oneShot(root, Sounds.RIDES[old.ride.style].dismount)
		end
		if new and old ~= new then
			oneShot(root, Sounds.RIDES[new.ride.style].mount)
		end
		was = now
		task.defer(drawRide, who) -- after my own mount / dismount has run
	end)
	who.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		drawRide(who)
	end)
	if who.Character then
		task.spawn(drawRide, who)
	end
end

-- ===== Me: mount / dismount =====

local function stance(humanoid: Humanoid): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local character = humanoid.Parent
	local animate = character and character:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild("idle")
	local found = holder and holder:FindFirstChildWhichIsA("Animation")
	local animation = found or Instance.new("Animation")
	if not found then
		animation.AnimationId = IDLE_FALLBACK
	end
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok or not track then
		return nil
	end
	track.Priority = Enum.AnimationPriority.Action -- over the walk / run, so the legs stay still on the board
	track.Looped = true
	track:Play(0.2)
	return track
end

local function dismount()
	local m = mounted
	if not m then
		return
	end
	mounted = nil
	local h = m.humanoid
	if h.Parent then
		h.HipHeight = m.baseHip
		local speed = RIDES[m.ride].ride.speed
		if h.WalkSpeed == speed then -- only undo my speed (a frozen cashier / edit mode keeps its 0)
			h.WalkSpeed = WALK
		end
	end
	if m.track then
		m.track:Stop(0.2)
		-- reference hygiene (perf Phase 3.3): unload the stance track after its fade so the
		-- Animator doesn't keep one loaded track per mount for the rest of the character's life
		local track = m.track
		task.delay(0.3, function()
			track:Destroy()
		end)
	end
	if button then
		HudKit.SetActive(button, false)
	end
	log("off", m.ride)
end

local function mount(rideId: string, h: Humanoid)
	dismount()
	local ride = RIDES[rideId]
	mounted = { ride = rideId, humanoid = h, baseHip = h.HipHeight, track = nil }
	local lift = ride.ride.lift
	if ride.ride.style == "Skates" and h.Parent then
		lift = skateLift(h.Parent :: Model) or lift -- the Blender skates' real height for my feet
	end
	h.HipHeight = mounted.baseHip + lift
	if h.WalkSpeed > 0 then
		h.WalkSpeed = ride.ride.speed
	end
	if ride.ride.style ~= "Skates" and h.RigType == Enum.HumanoidRigType.R6 then
		mounted.track = stance(h) -- R15 riders get the procedural ride animation instead (animate)
	end
	if button then
		HudKit.SetActive(button, true)
	end
	log("on", rideId, "speed", ride.ride.speed)
end

local function ask(rideId: string)
	if os.clock() - lastAsk < 0.4 then
		return -- no double taps (the server allows 3 a second)
	end
	lastAsk = os.clock()
	Remotes.RequestSetRide:FireServer(rideId)
end

local function blocked(h: Humanoid?): boolean
	local camera = workspace.CurrentCamera
	return h == nil or h.Health <= 0 or h.SeatPart ~= nil or (camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable)
end

-- The HUD tile / Q: off if I'm riding, else my preferred (or fastest) owned ride.
function RideController.Toggle()
	if player:GetAttribute("DF_Ride") then
		ask("")
		return
	end
	local mine = owned()
	if #mine == 0 then
		return
	end
	local c = player.Character
	if blocked(c and c:FindFirstChildOfClass("Humanoid")) then
		return
	end
	local pick = if preferred and table.find(mine, preferred) then preferred else mine[#mine]
	ask(pick)
end

-- My Perks: ride this one now (and use it for the HUD tile from now on).
function RideController.Choose(rideId: string)
	if RIDES[rideId] == nil then
		return
	end
	preferred = rideId
	if player:GetAttribute("DF_Ride") == rideId then
		ask("")
	else
		ask(rideId)
	end
end

function RideController.IsRiding(): boolean
	return mounted ~= nil
end

function RideController.Current(): string?
	return player:GetAttribute("DF_Ride")
end

-- The ride passes, slowest first (for the Corner's My Perks row).
function RideController.List(): { any }
	local out = {}
	for _, id in ORDER do
		table.insert(out, RIDES[id])
	end
	return out
end

local function refreshButton()
	if button then
		button.Visible = #owned() > 0
	end
end

function RideController.Init(controllers)
	others = controllers
end

function RideController.Start()
	for _, who in Players:GetPlayers() do
		watchPlayer(who)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	ContextActionService:BindAction("DF_Ride", function(_, state)
		if state == Enum.UserInputState.Begin then
			RideController.Toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Q)

	task.spawn(function()
		if not SHOW_HUD_TILE then
			log("Ride tile hidden (rides are hotbar gears now); Q still works")
			return
		end
		local skin = others.HudSkinController
		button = skin and skin.HudButton("Ride", "")
		if not button then
			log("no HUD column: Ride tile not added (Q still works)")
			return
		end
		button.Activated:Connect(RideController.Toggle)
		-- HudLayoutController skins the tile (and may set Visible later): keep it visible only for ride owners
		button:GetPropertyChangedSignal("Visible"):Connect(function()
			local want = #owned() > 0
			if button and button.Visible ~= want then
				button.Visible = want
			end
		end)
		local face = button:WaitForChild("DfFace", 10)
		if face then
			local emoji = Instance.new("TextLabel")
			emoji.Name = "RideEmoji"
			emoji.BackgroundTransparency = 1
			emoji.AnchorPoint = Vector2.new(0.5, 0.5)
			emoji.Position = UDim2.fromScale(0.5, 0.42)
			emoji.Size = UDim2.fromScale(0.62, 0.62)
			emoji.Text = "🛹"
			emoji.TextScaled = true
			emoji.ZIndex = 6
			emoji.Parent = face
		end
		refreshButton()
	end)
	ClientState.OnChanged("entitlements", function()
		refreshButton()
		-- a ride I no longer own: the server already cleared DF_Ride; nothing else to do here
	end)

	player.CharacterAdded:Connect(function()
		mounted = nil -- the new humanoid starts with its own hip height and speed
		if player:GetAttribute("DF_Ride") then
			ask("") -- you respawn on foot
		end
	end)

	-- follow DF_Ride (the server's answer) and step off when I sit down, restore or die
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.15 then
			return
		end
		since = 0
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local want = player:GetAttribute("DF_Ride")
		if want and blocked(h) then
			dismount()
			ask("")
			return
		end
		if want and h and RIDES[want] then
			if mounted == nil or mounted.ride ~= want or mounted.humanoid ~= h then
				mount(want, h)
				task.defer(drawRide, player) -- redraw from the hip I had before the lift
			elseif h.WalkSpeed > 0 and h.WalkSpeed ~= RIDES[want].ride.speed and h.WalkSpeed <= 26 then
				h.WalkSpeed = RIDES[want].ride.speed -- something reset it to a walk / run (0 = frozen: leave it)
			end
		elseif mounted then
			dismount()
		end
	end)
	RunService.Stepped:Connect(function(_, dt)
		animate(dt)
	end)
	log("ready:", #ORDER, "rides; Q or the Ride tile")
end

return RideController
