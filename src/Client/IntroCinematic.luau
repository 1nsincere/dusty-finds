-- IntroCinematic.luau (StarterPlayerScripts.Client.IntroCinematic)
-- Purpose: the intro's opening shot (docs/24 scenes 1-2, "movie cut"): one unbroken camera move. Night sky and clouds
-- with the opening words, tilt down as my avatar rows in below, sway with the strokes, swerve past the Sunset Peaks,
-- then rise to the dark town as its last light dies. Everything is built here, this client only.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Intro (Sea, Lines.Opening).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local Intro = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Intro"))

local IntroCinematic = {}

local STEP = "IntroCinematic"
local STROKE = 2.3 -- seconds per paddle stroke
local PADDLE = 4.7 -- studs, grip to blade tip
local SEAT = Vector3.new(0, 0.75, -1.4) -- where I sit, in boat space (+Z is the bow, toward the town)
local LAMP = Vector3.new(0, 3.1, 6.6)

local CREAM_HULL = Color3.fromRGB(214, 200, 170)
local TEAL = Color3.fromRGB(36, 120, 124)
local RED = Color3.fromRGB(160, 56, 44)
local WOOD = Color3.fromRGB(120, 82, 50)
local BAMBOO = Color3.fromRGB(176, 146, 92)
local WARM = Color3.fromRGB(255, 190, 110)

local function make(className: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(className)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = Enum.Material.Wood
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function smooth(a: number, b: number, x: number): number
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 outside [fadeIn, fadeOut + 0.8], 1 in the middle: how visible an opening line is at time x
local function shown(fadeIn: number, fadeOut: number, x: number): number
	return smooth(fadeIn, fadeIn + 0.9, x) * (1 - smooth(fadeOut, fadeOut + 0.8, x))
end

-- ===== the night sky (scene 1) =====

-- a copy of one of the town's own sky clouds (workspace.Environment.Backdrop.SkyClouds), so the sky matches the art
-- style. Returns nil if the clouds are not there (then the sky just has the moon and stars).
local function copyCloud(parent: Instance, index: number, at: Vector3, scale: number): Model?
	local env = workspace:FindFirstChild("Environment")
	local backdrop = env and env:FindFirstChild("Backdrop")
	local source = backdrop and backdrop:FindFirstChild("SkyClouds")
	local list = source and source:GetChildren() or {}
	local pick = list[(index - 1) % math.max(#list, 1) + 1]
	if not (pick and pick:IsA("Model")) then
		return nil
	end
	local cloud = pick:Clone()
	for _, d in cloud:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
		end
	end
	cloud:ScaleTo(cloud:GetScale() * scale)
	cloud:PivotTo(CFrame.new(at))
	cloud.Parent = parent
	return cloud
end

-- the moon: a billboard disc with a wide soft halo (Lighting's own moon is not up at this clock time)
local function buildMoon(parent: Instance, at: Vector3)
	local anchor = part(parent, { Size = Vector3.one, Transparency = 1, Position = at })
	local board = make("BillboardGui", anchor, { Size = UDim2.fromScale(90, 90), LightInfluence = 0, Brightness = 2, MaxDistance = 5000 })
	for i = 1, 6 do
		local size = if i == 6 then 0.16 else 1 - (i - 1) * 0.17
		local disc = make("Frame", board, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size, size),
			BackgroundColor3 = if i == 6 then Color3.fromRGB(246, 244, 232) else Color3.fromRGB(190, 205, 255),
			BackgroundTransparency = if i == 6 then 0 else 0.94 - i * 0.01, BorderSizePixel = 0,
		})
		make("UICorner", disc, { CornerRadius = UDim.new(1, 0) })
	end
end

-- ===== the banca =====

type Piece = { part: BasePart, offset: CFrame }

-- a beam from a to b (boat space)
local function beam(model: Model, a: Vector3, b: Vector3, width: number, height: number, color: Color3, material: Enum.Material?): Part
	return part(model, {
		Size = Vector3.new(width, height, (b - a).Magnitude + 0.08), CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = color, Material = material or Enum.Material.WoodPlanks,
	})
end

local function pole(model: Model, a: Vector3, b: Vector3, thick: number): Part
	return part(model, {
		Shape = Enum.PartType.Cylinder, Size = Vector3.new((b - a).Magnitude + 0.1, thick, thick),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), Color = BAMBOO,
	})
end

local function buildBanca(): Model
	local model = Instance.new("Model")
	model.Name = "IntroBanca"
	local LENGTH, HALF, SEGMENTS = 15, 1.7, 18
	local function station(i: number): (number, number, number)
		local u = i / SEGMENTS * 2 - 1 -- -1 stern .. 1 bow
		local z = u * LENGTH / 2
		local width = HALF * (1 - math.abs(u) ^ 2.2) + 0.1
		local sheer = 1.0 + 1.0 * math.abs(u) ^ 3.5 -- both ends sweep up
		return z, width, sheer
	end
	-- each strake: width factor and height factor at its lower and upper edge
	local strakes = {
		{ 0.35, -0.25, 0.8, 0.3, TEAL },
		{ 0.8, 0.3, 0.96, 0.75, CREAM_HULL },
		{ 0.96, 0.75, 1.02, 1.0, RED },
	}
	for i = 0, SEGMENTS - 1 do
		local z0, w0, s0 = station(i)
		local z1, w1, s1 = station(i + 1)
		for _, side in { -1, 1 } do
			for _, s in strakes do
				local low0 = Vector3.new(side * w0 * s[1], s0 * s[2], z0)
				local low1 = Vector3.new(side * w1 * s[1], s1 * s[2], z1)
				local high0 = Vector3.new(side * w0 * s[3], s0 * s[4], z0)
				local high1 = Vector3.new(side * w1 * s[3], s1 * s[4], z1)
				local a, b = (low0 + high0) / 2, (low1 + high1) / 2
				local along = (b - a)
				local up = ((high0 - low0) + (high1 - low1)) / 2
				local right = up:Cross(along).Unit
				part(model, {
					Size = Vector3.new(0.16, up.Magnitude + 0.12, along.Magnitude + 0.2),
					CFrame = CFrame.fromMatrix((a + b) / 2, right, along.Unit:Cross(right)),
					Color = s[5], Material = Enum.Material.WoodPlanks,
				})
			end
			beam(model, Vector3.new(side * w0 * 1.02, s0 + 0.06, z0), Vector3.new(side * w1 * 1.02, s1 + 0.06, z1), 0.24, 0.16, WOOD)
		end
		beam(model, Vector3.new(0, -0.18, z0), Vector3.new(0, -0.18, z1), (w0 + w1) * 0.45, 0.14, WOOD)
	end
	-- upswept stem and stern posts
	beam(model, Vector3.new(0, 1.7, 7.3), Vector3.new(0, 3.5, 8.3), 0.22, 0.34, RED)
	beam(model, Vector3.new(0, 1.7, -7.3), Vector3.new(0, 2.9, -8.1), 0.22, 0.34, RED)
	-- seats
	for _, z in { SEAT.Z, 2.6, -4.4 } do
		part(model, { Size = Vector3.new(3.1, 0.18, 0.8), CFrame = CFrame.new(0, SEAT.Y - 0.1, z), Color = WOOD })
	end
	-- outriggers (katig): two arched arms and a bamboo float each side
	for _, z in { 2.8, -3.4 } do
		for _, side in { -1, 1 } do
			pole(model, Vector3.new(0, 1.25, z), Vector3.new(side * 2.6, 1.45, z), 0.22)
			pole(model, Vector3.new(side * 2.6, 1.45, z), Vector3.new(side * 4.3, 0.15, z), 0.2)
		end
	end
	for _, side in { -1, 1 } do
		pole(model, Vector3.new(side * 4.3, 0.1, -5.4), Vector3.new(side * 4.3, 0.1, 4.6), 0.34)
		pole(model, Vector3.new(side * 4.3, 0.1, 4.6), Vector3.new(side * 4.3, 0.55, 6.2), 0.28)
	end
	-- the bow lantern
	pole(model, Vector3.new(0, 1.2, 6.6), Vector3.new(0, LAMP.Y + 0.55, 6.6), 0.16)
	local glass = part(model, {
		Name = "Lamp", Size = Vector3.new(0.5, 0.6, 0.5), CFrame = CFrame.new(LAMP + Vector3.new(0, 0, 0.3)),
		Color = WARM, Material = Enum.Material.Neon, Transparency = 0.15,
	})
	for _, y in { -0.38, 0.38 } do
		part(model, { Size = Vector3.new(0.7, 0.14, 0.7), CFrame = glass.CFrame * CFrame.new(0, y, 0), Color = Color3.fromRGB(48, 38, 28), Material = Enum.Material.Metal })
	end
	make("PointLight", glass, { Color = WARM, Brightness = 2.4, Range = 22, Shadows = true })
	-- a faint cool fill so my face reads against the dusk
	local fill = part(model, { Name = "Fill", Size = Vector3.one * 0.2, CFrame = CFrame.new(-3.5, 4.5, 1.5), Transparency = 1 })
	make("PointLight", fill, { Color = Color3.fromRGB(150, 175, 255), Brightness = 1.8, Range = 18, Shadows = false })
	return model
end

-- ===== my avatar as the paddler (joints posed by code; hands placed on the paddle by two-bone IK) =====

type Joint = { object: any, c0: CFrame, c1: CFrame }
type Rig = { model: Model, root: BasePart, joints: { [string]: Joint } }

local function buildRig(): Rig?
	local character = Players.LocalPlayer.Character
	if character == nil then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if copy == nil then
		return nil
	end
	local root = copy:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		copy:Destroy()
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Animator") or d:IsA("ParticleEmitter")
			or d:IsA("Highlight") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Trail") then -- title auras stay off the boat
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
		end
	end
	local joints: { [string]: Joint } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("Motor6D") then
			joints[d.Name] = { object = d, c0 = d.C0, c1 = d.C1 }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			joints[d.Name] = { object = d, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame }
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.EvaluateStateMachine = false
	end
	root.Anchored = true
	copy.Name = "IntroPaddler"
	return { model = copy, root = root, joints = joints }
end

-- moves one joint by `turn` and returns where its child part now is
local function bend(rig: Rig, name: string, parent: CFrame, turn: CFrame): CFrame
	local j = rig.joints[name]
	if j == nil then
		return parent
	end
	j.object.Transform = turn
	return parent * j.c0 * turn * j.c1:Inverse()
end

-- points a joint's child so that its bone (this joint -> `tip` in child space) aims along `direction`
local function aim(rig: Rig, name: string, parent: CFrame, tip: Vector3, direction: Vector3): CFrame
	local j = rig.joints[name]
	local frame = parent * j.c0
	local rest = frame * j.c1:Inverse()
	local bone = rest:VectorToWorldSpace(tip - j.c1.Position)
	local rotation = CFrame.fromRotationBetweenVectors(bone.Unit, direction.Unit) * rest.Rotation
	local result = CFrame.new(frame.Position) * rotation * CFrame.new(-j.c1.Position)
	j.object.Transform = frame:Inverse() * result * j.c1
	return result
end

local function reach(rig: Rig, side: string, torso: CFrame, target: Vector3, pole: Vector3)
	local shoulder, elbow, wrist = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
	if not (shoulder and elbow and wrist) then
		return
	end
	local origin = (torso * shoulder.c0).Position
	local upper = (elbow.c0.Position - shoulder.c1.Position).Magnitude
	local lower = (wrist.c0.Position - elbow.c1.Position).Magnitude + wrist.c1.Position.Magnitude
	local toTarget = target - origin
	local distance = math.clamp(toTarget.Magnitude, math.abs(upper - lower) + 0.05, upper + lower - 0.02)
	local dir = toTarget.Unit
	local along = (upper * upper - lower * lower + distance * distance) / (2 * distance)
	local out = pole - dir * pole:Dot(dir)
	local elbowAt = origin + dir * along + out.Unit * math.sqrt(math.max(upper * upper - along * along, 0))
	local upperCf = aim(rig, side .. "Shoulder", torso, elbow.c0.Position, elbowAt - origin)
	local lowerCf = aim(rig, side .. "Elbow", upperCf, wrist.c0.Position, origin + dir * distance - elbowAt)
	bend(rig, side .. "Wrist", lowerCf, CFrame.identity)
end

-- The stroke, in boat space: where the top hand and the blade want to be. 0..0.55 = pull through the water, the rest =
-- the blade swings forward through the air. The paddle side is my right (-X, since I face +Z).
local function stroke(phase: number): (Vector3, Vector3, number)
	local pull = math.clamp(phase / 0.55, 0, 1)
	local back = math.clamp((phase - 0.55) / 0.45, 0, 1)
	local k = if phase < 0.55 then pull * pull * (3 - 2 * pull) else 1 - back * back * (3 - 2 * back)
	local lift = if phase < 0.55 then 0 else math.sin(back * math.pi)
	local top = Vector3.new(-0.75 - lift * 0.15, 2.75 - k * 0.45 + lift * 0.1, 0.35 - k * 0.55)
	local blade = Vector3.new(-2.85 - lift * 0.45, -0.75 + lift * 1.5, 2.1 - k * 4.2)
	return top, blade, k
end

local function pose(rig: Rig, boat: CFrame, phase: number, now: number)
	local top, blade, k = stroke(phase)
	local root = boat * CFrame.new(SEAT + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.pi, 0) -- face the bow
	rig.root.CFrame = root
	local breathe = math.sin(now * 2.2) * 0.012
	local lower = bend(rig, "Root", root, CFrame.identity)
	-- lean into the catch, sit up through the pull, and turn the shoulders with the paddle
	local torso = bend(rig, "Waist", lower, CFrame.Angles(math.rad(-20 + 17 * k) + breathe, math.rad(-14 + 24 * k), math.rad(-5)))
	bend(rig, "Neck", torso, CFrame.Angles(math.rad(10 - 9 * k), math.rad(11 - 19 * k), math.rad(3)))
	for _, side in { "Left", "Right" } do
		local spread = if side == "Left" then -1 else 1
		local thigh = bend(rig, side .. "Hip", lower, CFrame.Angles(math.rad(92), 0, math.rad(7 * spread)))
		local shin = bend(rig, side .. "Knee", thigh, CFrame.Angles(math.rad(-68), 0, 0))
		bend(rig, side .. "Ankle", shin, CFrame.Angles(math.rad(-16), 0, 0))
	end
	local grip = boat:PointToWorldSpace(top)
	local shaft = (boat:PointToWorldSpace(blade) - grip).Unit
	local right = boat:VectorToWorldSpace(Vector3.new(-1, 0, 0))
	local down = -boat.UpVector
	reach(rig, "Left", torso, grip, down - right * 0.7)
	reach(rig, "Right", torso, grip + shaft * 1.55, down + right * 0.8)
end

local function placePaddle(paddle: { Piece }, boat: CFrame, phase: number): Vector3
	local top, blade = stroke(phase)
	local grip = boat:PointToWorldSpace(top)
	local tip = grip + (boat:PointToWorldSpace(blade) - grip).Unit * PADDLE
	local frame = CFrame.lookAt(grip, tip, boat.RightVector)
	for _, piece in paddle do
		piece.part.CFrame = frame * piece.offset
	end
	return tip
end

local function buildPaddle(parent: Instance): { Piece }
	local function piece(size: Vector3, z: number, color: Color3): Piece
		return { part = part(parent, { Size = size, Color = color }), offset = CFrame.new(0, 0, -z) }
	end
	return {
		piece(Vector3.new(0.17, 0.17, PADDLE - 1.3), (PADDLE - 1.3) / 2, WOOD),
		piece(Vector3.new(0.5, 0.2, 0.2), 0, WOOD),
		piece(Vector3.new(0.09, 0.62, 1.4), PADDLE - 0.7, Color3.fromRGB(150, 104, 62)),
	}
end

-- ===== water =====

local function ripple(folder: Instance, at: Vector3, size: number, seconds: number)
	local disc = part(folder, { Size = Vector3.new(0.6, 0.05, 0.6), CFrame = CFrame.new(at), Transparency = 1 })
	local gui = make("SurfaceGui", disc, { Face = Enum.NormalId.Top, CanvasSize = Vector2.new(256, 256), LightInfluence = 0.4 })
	local ring = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1 })
	make("UICorner", ring, { CornerRadius = UDim.new(0.5, 0) })
	local line = make("UIStroke", ring, { Color = Color3.fromRGB(205, 225, 235), Thickness = 5, Transparency = 0.45 })
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(disc, info, { Size = Vector3.new(size, 0.05, size) }):Play()
	TweenService:Create(line, info, { Transparency = 1, Thickness = 1 }):Play()
	task.delay(seconds, function()
		disc:Destroy()
	end)
end

local function wake(boatPart: BasePart, x: number, z: number, width: number)
	local a = make("Attachment", boatPart, { Position = Vector3.new(x - width / 2, 0, z) })
	local b = make("Attachment", boatPart, { Position = Vector3.new(x + width / 2, 0, z) })
	make("Trail", boatPart, {
		Attachment0 = a, Attachment1 = b, Lifetime = 2.6, LightInfluence = 0.5, FaceCamera = false,
		Color = ColorSequence.new(Color3.fromRGB(200, 220, 232)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) }),
		WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.8) }),
	})
end

-- ===== the camera: one smooth curve through the keys =====

-- ease = the camera settles on this key (no speed through it). Use it where the look target jumps between near (the
-- boat) and far (sky, peaks, town): a moving slope there makes the camera swing past the shot.
type Key = { t: number, eye: Vector3, look: Vector3, fov: number, eyeWorld: boolean?, lookWorld: boolean?, ease: boolean? }

local function hermite(p: { any }, t: { number }, i: number, x: number, eases: { boolean }?): any
	local function slope(n: number): any
		local a, b = math.max(n - 1, 1), math.min(n + 1, #p)
		if n == 1 or n == #p or (eases and eases[n]) then
			return (p[b] - p[a]) * 0 -- ease out of the first key and into the last
		end
		return (p[b] - p[a]) / (t[b] - t[a])
	end
	local h = t[i + 1] - t[i]
	local u = math.clamp((x - t[i]) / h, 0, 1)
	local u2, u3 = u * u, u * u * u
	return p[i] * (2 * u3 - 3 * u2 + 1) + slope(i) * ((u3 - 2 * u2 + u) * h) + p[i + 1] * (-2 * u3 + 3 * u2) + slope(i + 1) * ((u3 - u2) * h)
end

local function cameraAt(keys: { Key }, x: number, base: Vector3): (CFrame, number)
	local times, eyes, looks, fovs, eases = {}, {}, {}, {}, {}
	for i, key in keys do
		times[i] = key.t
		eases[i] = key.ease == true
		eyes[i] = if key.eyeWorld then key.eye else base + key.eye
		looks[i] = if key.lookWorld then key.look else base + key.look
		fovs[i] = key.fov
	end
	local i = 1
	while i < #keys - 1 and x > times[i + 1] do
		i += 1
	end
	return CFrame.lookAt(hermite(eyes, times, i, x), hermite(looks, times, i, x, eases)), hermite(fovs, times, i, x)
end

-- ===== sound =====

local function loop(folder: Instance, id: string, volume: number): Sound
	local s = make("Sound", folder, { SoundId = id, Volume = 0, Looped = true })
	s:Play()
	TweenService:Create(s, TweenInfo.new(1.5), { Volume = volume }):Play()
	return s
end

local function once(folder: Instance, id: string, volume: number, speed: number)
	local s = make("Sound", folder, { SoundId = id, Volume = volume, PlaybackSpeed = speed })
	s:Play()
end

-- ===== the shot =====

-- screen = the intro's ScreenGui; black = its full-screen fade frame (starts black here, ends black);
-- cancelled() = skipped or finished by the server. Yields until the shot ends. Cleans up after itself, also on error.
function IntroCinematic.Play(screen: ScreenGui, black: Frame, cancelled: () -> boolean)
	local S = Intro.Sea
	local camera = workspace.CurrentCamera
	local undo: { () -> () } = {}
	local folder = make("Folder", workspace, { Name = "IntroOpening" })
	local sounds = make("Folder", SoundService, { Name = "IntroOpeningSounds" })
	table.insert(undo, function()
		folder:Destroy()
		for _, s in sounds:GetChildren() do
			TweenService:Create(s, TweenInfo.new(1), { Volume = 0 }):Play()
		end
		task.delay(1.2, function()
			sounds:Destroy()
		end)
	end)

	local ok, err = pcall(function()
		black.BackgroundTransparency = 0

		local banca = buildBanca()
		banca.Parent = folder
		local pieces: { Piece } = {}
		for _, d in banca:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(pieces, { part = d, offset = d.CFrame })
			end
		end
		local keel = part(folder, { Size = Vector3.one * 0.2, Transparency = 1, CFrame = CFrame.new(S.from) })
		wake(keel, 0, -7, 1.6)
		wake(keel, -4.3, -5.4, 0.4)
		wake(keel, 4.3, -5.4, 0.4)
		local paddle = buildPaddle(folder)
		local rig = buildRig()
		if rig then
			rig.model.Parent = folder
		end

		local splashAt = part(folder, { Size = Vector3.one * 0.2, Transparency = 1 })
		local splash = make("ParticleEmitter", splashAt, {
			Enabled = false, Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(215, 232, 242)),
			Lifetime = NumberRange.new(0.35, 0.65), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(45, 45),
			Acceleration = Vector3.new(0, -26, 0), LightInfluence = 0.3,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(1, 0) }),
		})

		-- the lamp's broken reflection on the water: short streaks that shiver
		local rng = Random.new(7)
		local glints = {}
		for i = 1, 16 do
			local streak = part(folder, { Color = WARM, Material = Enum.Material.Neon, Size = Vector3.new(0.3, 0.02, 0.05) })
			glints[i] = { part = streak, z = LAMP.Z + 1 + i * 0.28, width = rng:NextNumber(0.15, 0.8) * (1 - i / 22), speed = rng:NextNumber(2, 5), seed = rng:NextNumber(0, 6) }
		end

		-- the town's last light, high over the plaza
		local glowPart = part(folder, { Size = Vector3.one, Transparency = 1, Position = S.townGlow })
		local board = make("BillboardGui", glowPart, { Size = UDim2.fromScale(52, 52), LightInfluence = 0, Brightness = 3, MaxDistance = 3000 })
		local halos = {}
		for i = 1, 7 do
			local size = (8 - i) / 7
			local halo = make("Frame", board, {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(size ^ 1.6, size ^ 1.6),
				BackgroundColor3 = WARM:Lerp(Color3.fromRGB(255, 244, 214), (i - 1) / 6), BorderSizePixel = 0,
			})
			make("UICorner", halo, { CornerRadius = UDim.new(1, 0) })
			halos[i] = { frame = halo, base = if i == 7 then 0 else 0.95 - i * 0.045 }
		end
		local townLight = make("PointLight", glowPart, { Color = WARM, Range = 60, Brightness = 3 })

		-- the look: blue hour, soft background, a gentle film grade
		local clockWas, exposureWas = Lighting.ClockTime, Lighting.ExposureCompensation
		local dark = Lighting:FindFirstChild("IntroDark") :: ColorCorrectionEffect?
		if dark then
			dark.Enabled = false
		end
		for _, effect in Lighting:GetChildren() do
			if effect:IsA("DepthOfFieldEffect") and effect.Enabled then
				effect.Enabled = false
				table.insert(undo, function()
					effect.Enabled = true
				end)
			end
		end
		local depth = make("DepthOfFieldEffect", Lighting, { Name = "IntroDepth", InFocusRadius = 6, NearIntensity = 0.15, FarIntensity = 0.45 })
		local grade = make("ColorCorrectionEffect", Lighting, { Name = "IntroFilm", Contrast = 0.12, Saturation = 0.05, TintColor = Color3.fromRGB(214, 224, 255) })
		table.insert(undo, function()
			depth:Destroy()
			grade:Destroy()
			Lighting.ClockTime, Lighting.ExposureCompensation = clockWas, exposureWas
			if dark and dark.Parent then
				dark.Enabled = true
			end
		end)
		local music = SoundService:FindFirstChild("DF_Music") :: SoundGroup?
		if music then
			local was = music.Volume
			music.Volume = 0
			table.insert(undo, function()
				TweenService:Create(music, TweenInfo.new(2), { Volume = was }):Play()
			end)
		end
		-- the Christmas snow reads as soap bubbles at this distance: off for the shot
		for _, d in workspace:GetDescendants() do
			if d:IsA("ParticleEmitter") and d.Enabled and d.Parent and d.Parent.Name == "SnowEmitter" then
				d.Enabled = false
				d:Clear()
				table.insert(undo, function()
					d.Enabled = true
				end)
			end
		end
		loop(sounds, "rbxassetid://78025480791776", 0.55) -- gentle waves
		loop(sounds, "rbxassetid://9112764040", 0.2) -- crickets

		local bars = {}
		for _, top in { true, false } do
			local bar = make("Frame", screen, {
				AnchorPoint = Vector2.new(0, if top then 0 else 1), Position = UDim2.fromScale(0, if top then 0 else 1),
				Size = UDim2.fromScale(1, 0.115), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 18,
			})
			bars[#bars + 1] = bar
		end
		table.insert(undo, function()
			for _, bar in bars do
				bar:Destroy()
			end
		end)

		-- scene 1: the night sky, ahead of the boat. The clouds drift, the moon hangs over the town side.
		-- The sky shot looks SOUTH, back where the boat comes from, so the tilt down onto it is a real tilt (no turn).
		-- Screen right is +X here. The skybox islands sit on the horizon.
		local clouds: { { model: Model, drift: number } } = {}
		for i, c in {
			{ Vector3.new(-68, 66, -142), 0.5, 1.6 }, { Vector3.new(110, 76, -152), 0.55, 2.2 },
			{ Vector3.new(-58, 180, -232), 0.5, 1.3 }, { Vector3.new(72, 150, -232), 0.42, 2.6 },
		} do
			local model = copyCloud(folder, i, S.from + c[1], c[2])
			if model then
				table.insert(clouds, { model = model, drift = c[3] })
			end
		end
		buildMoon(folder, S.from + Vector3.new(342, 260, -142)) -- upper right, clear of the words

		-- the opening words (Config Intro.Lines.Opening): the first over the sky, the second over the sea
		local words = {}
		for i, line in Intro.Lines.Opening do
			local label = make("TextLabel", screen, {
				Name = "IntroOpeningLine" .. i, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, if i == 1 then 0.46 else 0.8), Size = UDim2.fromScale(0.86, 0.07),
				BackgroundTransparency = 1, Text = line, TextScaled = true, TextTransparency = 1, TextStrokeTransparency = 1,
				TextColor3 = Color3.fromRGB(255, 246, 228), TextStrokeColor3 = Color3.fromRGB(10, 12, 24), ZIndex = 19,
				FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular, Enum.FontStyle.Italic),
			})
			make("UITextSizeConstraint", label, { MaxTextSize = 34, MinTextSize = 14 })
			words[i] = label
		end
		table.insert(undo, function()
			for _, label in words do
				label:Destroy()
			end
		end)

		-- the camera path. World keys (eyeWorld/lookWorld) hang still in the sky; the rest ride with the boat.
		-- 0-5 s sky, 5 tilt down onto the boat rowing in below, 6.6-8.4 close on me, 8.4-10.6 the swerve: an orbit round
		-- the boat to behind it, looking past me at the Sunset Peaks (west), 12.8 rise over the town as its light dies.
		-- Orbit keys look at the boat so the camera never turns more than ~60 degrees between two keys.
		local town = Vector3.new(-105, 24, S.townGlow.Z)
		local skyEye = S.from + Vector3.new(6, 5.5, 44)
		local keys: { Key } = {
			{ t = 0, eye = skyEye, eyeWorld = true, look = S.from + Vector3.new(30, 108, -62), lookWorld = true, fov = 62 },
			{ t = 2.8, eye = skyEye + Vector3.new(0, 0.4, 0), eyeWorld = true, look = S.from + Vector3.new(46, 100, -77), lookWorld = true, fov = 60 },
			{ t = 5, eye = skyEye, eyeWorld = true, look = Vector3.new(0, 1.4, 1), fov = 46, ease = true },
			{ t = 6.6, eye = Vector3.new(0.4, 2, 16), look = Vector3.new(0, 1.0, 7), fov = 36 },
			{ t = 8.4, eye = Vector3.new(-6.5, 3.2, 9), look = Vector3.new(-0.5, 2.1, 0), fov = 38 },
			{ t = 9.2, eye = Vector3.new(-11, 4, -1), look = Vector3.new(0, 2, 0), fov = 40 },
			{ t = 9.9, eye = Vector3.new(-6, 5, -11), look = Vector3.new(0, 2.5, 2), fov = 44 },
			{ t = 10.6, eye = Vector3.new(7, 6, -12), look = Vector3.new(-30, 7, 22), fov = 48, ease = true }, -- the peaks past my shoulder
			{ t = 12.8, eye = Vector3.new(4, 46, -40), look = town, lookWorld = true, fov = 62, ease = true },
			{ t = 15, eye = Vector3.new(2, 52, -34), look = town, lookWorld = true, fov = 56 },
		}
		local LENGTH = keys[#keys].t
		local LIGHT_DIES = 13 -- the town's last light starts to stutter here

		local cameraWas = camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
		table.insert(undo, function()
			camera.FieldOfView = cameraWas
		end)

		local elapsed, travelled, lastPhase = 0, 0, 0
		local function frame(dt: number)
			elapsed += dt
			-- Studio only: workspace:SetAttribute("IntroShotTime", 4.2) on the client freezes the shot there to look at it
			local hold = RunService:IsStudio() and workspace:GetAttribute("IntroShotTime")
			local now = os.clock()
			local phase = (elapsed / STROKE + 0.7) % 1
			-- the boat surges with each pull and glides between them
			local speed = S.speed * (1 + 0.45 * math.sin((phase - 0.1) * math.pi * 2))
			travelled += speed * dt
			if type(hold) == "number" then
				elapsed = hold
				travelled = S.speed * hold -- keep the boat where it would be at that time, so the frozen frame is true
				phase = (elapsed / STROKE + 0.7) % 1
			end
			local base = S.from + Vector3.new(0, 0, travelled)
			local boat = CFrame.new(base + Vector3.new(0, math.sin(now * 1.5) * 0.09, 0))
				* CFrame.Angles(math.sin(now * 1.1) * 0.012 - math.sin(phase * math.pi * 2) * 0.012, 0, math.sin(now * 1.35) * 0.018)
			for _, piece in pieces do
				piece.part.CFrame = boat * piece.offset
			end
			keel.CFrame = CFrame.new(base.X, S.waterY + 0.08, base.Z)
			if rig then
				pose(rig, boat, phase, now)
			end
			local tip = placePaddle(paddle, boat, phase)
			local entry = Vector3.new(tip.X, S.waterY + 0.1, tip.Z)
			if phase < lastPhase then -- the catch: the blade goes in
				splashAt.Position = entry
				splash:Emit(16)
				ripple(folder, entry, 5, 1.8)
				once(sounds, "rbxasset://sounds/impact_water.mp3", 0.22, rng:NextNumber(1.15, 1.35))
			elseif lastPhase < 0.55 and phase >= 0.55 then -- the blade comes out, dripping
				splashAt.Position = entry
				splash:Emit(8)
				ripple(folder, entry, 3.5, 1.4)
			end
			lastPhase = phase

			for _, g in glints do
				local shimmer = math.sin(now * g.speed + g.seed)
				g.part.Size = Vector3.new(g.width * (0.65 + 0.35 * shimmer), 0.02, 0.05)
				g.part.CFrame = CFrame.new(base.X + math.sin(now * 1.7 + g.seed) * 0.22, S.waterY + 0.12, base.Z + g.z)
				g.part.Transparency = 0.55 + 0.3 * (0.5 + 0.5 * shimmer)
			end

			-- the last light: steady, then it stutters and dies
			local life = 0.9 + 0.1 * math.sin(now * 3)
			if elapsed > LIGHT_DIES then
				local flicker = if elapsed < LIGHT_DIES + 0.7 then (if math.sin(elapsed * 41) + math.sin(elapsed * 23) > 0.3 then 0.15 else 0.9) else 1
				life = flicker * (1 - smooth(LIGHT_DIES + 0.6, LIGHT_DIES + 1, elapsed))
			end
			if elapsed < 6 then -- the sky is out of shot after the tilt: stop moving the clouds
				for _, cloud in clouds do
					cloud.model:PivotTo(cloud.model:GetPivot() + Vector3.new(cloud.drift * dt, 0, 0))
				end
			end
			for i, label in words do
				local k = if i == 1 then shown(0.9, 4, elapsed) else shown(6.6, 9.4, elapsed)
				label.TextTransparency = 1 - k
				label.TextStrokeTransparency = 1 - k * 0.6
			end
			for _, halo in halos do
				halo.frame.BackgroundTransparency = 1 - (1 - halo.base) * life
			end
			townLight.Brightness = 3 * life

			local view, fov = cameraAt(keys, elapsed, base)
			-- a handheld drift always, and while the camera rides the boat it rolls and dips with each stroke
			local ride = smooth(4.6, 6.2, elapsed) * (1 - smooth(11.4, 12.6, elapsed))
			local beat = math.sin(phase * math.pi * 2)
			local sway = CFrame.new(0, beat * 0.12 * ride, 0)
				* CFrame.Angles(math.noise(now * 0.45, 1) * 0.006 - beat * 0.01 * ride, math.noise(now * 0.4, 7) * 0.006, math.sin(phase * math.pi * 2 + 1.2) * 0.022 * ride)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = view * sway
			camera.FieldOfView = fov
			camera.Focus = view
			-- sharp sky, then focus on me in the boat, then everything sharp again for the peaks and the town
			local sky = 1 - smooth(4.2, 5.4, elapsed)
			local reveal = math.max(smooth(9.4, 11.2, elapsed), sky)
			depth.FocusDistance = (view.Position - (base + Vector3.new(0, 2, 0))).Magnitude * (1 - reveal) + 220 * reveal
			depth.InFocusRadius = 6 + 200 * reveal
			depth.FarIntensity = 0.45 - 0.37 * reveal
			Lighting.ClockTime = 18.15
			-- lifted for the close-up so the boat reads, back to night for the town reveal
			Lighting.ExposureCompensation = 0.25
			-- set here every frame so the shot looks the same whatever time the server clock says
			Lighting.Brightness = 1.4
			Lighting.Ambient = Color3.fromRGB(62, 66, 96)
			Lighting.OutdoorAmbient = Color3.fromRGB(86, 96, 138)
			black.BackgroundTransparency = smooth(0.3, 2.2, elapsed) * (1 - smooth(LENGTH - 0.9, LENGTH - 0.1, elapsed))
		end

		frame(0)
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 5, frame)
		table.insert(undo, function()
			RunService:UnbindFromRenderStep(STEP)
		end)
		while elapsed < LENGTH and not cancelled() do
			task.wait()
		end
		black.BackgroundTransparency = 0
		if not cancelled() then
			once(sounds, "rbxasset://sounds/impact_water.mp3", 0.5, 0.55) -- the hull meets the pier
			task.wait(0.7)
		end
	end)

	for i = #undo, 1, -1 do
		pcall(undo[i])
	end
	if not ok then
		warn("[IntroCinematic] the opening broke:", err)
	end
end

return IntroCinematic
