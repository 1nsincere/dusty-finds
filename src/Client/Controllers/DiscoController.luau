-- DiscoController.luau (StarterPlayerScripts.Client.Controllers.DiscoController)
-- Purpose: the plaza disco of the Disco Fever admin event (docs/39_Admin_Events_Plan.md): a mirror ball comes down in the
-- warning, then slow coloured beams and dancing townspeople until the event ends. Looks only and only on this client: no
-- remotes, nothing in Workspace.Environment or Lighting is touched, and everything is removed again afterwards.
-- Colours fade slowly (never a hard flash); Reduce effects keeps the ball and the dancers but no moving beams.
-- Owner: Dev 3 (Sean). Depends on: Workspace attributes EventId / EventPhase (EventService), Config.Events, NpcKit, ClientState.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Events = require(Config:WaitForChild("Events"))
local ParkLife = require(Config:WaitForChild("ParkLife"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))

local DiscoController = {}
local DEBUG = RunService:IsStudio()

local BALL_HEIGHT = 17 -- studs above the plaza
local BALL_RADIUS = 2.6
local DANCE_RADIUS = 8
local BEAM_RADIUS = 12
local MOVE_RANGE = 260 -- past this the beams and the ball stand still (nobody sees them)
local COLORS = {
	Color3.fromRGB(255, 92, 205), Color3.fromRGB(120, 110, 255), Color3.fromRGB(70, 210, 255),
	Color3.fromRGB(110, 255, 170), Color3.fromRGB(255, 215, 90), Color3.fromRGB(255, 130, 90),
}
local COLOR_SECONDS = 4 -- one colour fades into the next over this long
local DANCES = { "rbxassetid://507771019", "rbxassetid://507776043", "rbxassetid://507777268" } -- Roblox's own dances

type Light = { top: Attachment, foot: Attachment, beam: Beam, pool: BasePart, offset: number }

local folder: Folder? = nil
local ball: BasePart? = nil
local ballAt = Vector3.zero
local groundAt = Vector3.zero
local lights: { Light } = {}
local connection: RBXScriptConnection? = nil
local token = 0 -- goes up with every change: late tasks of an older show stop

local function log(...)
	if DEBUG then
		print("[DiscoController]", ...)
	end
end

local function calm(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

-- Fewer dancers and beams on phones.
local function light(): boolean
	return calm() or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	p.Parent = parent
	return p
end

-- The plaza floor under `pos` (players' characters don't count).
local function floorAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else pos
end

local function colorAt(t: number, offset: number): Color3
	local at = (t / COLOR_SECONDS + offset) % #COLORS
	local i = math.floor(at)
	return COLORS[i + 1]:Lerp(COLORS[(i + 1) % #COLORS + 1], at - i)
end

-- ===== Building =====

local function buildBall(parent: Instance)
	local core = part({
		Name = "MirrorBall", Shape = Enum.PartType.Ball, Size = Vector3.one * BALL_RADIUS * 2, Color = Color3.fromRGB(150, 150, 175),
		Material = Enum.Material.Metal, Reflectance = 0.35, CFrame = CFrame.new(ballAt),
	}, parent)
	-- mirror tiles in rings around it, welded so turning the ball turns them all
	local rows = if light() then 5 else 7
	for row = 1, rows do
		local pitch = math.rad(-75 + 150 * (row - 1) / (rows - 1))
		local count = math.max(5, math.floor((if light() then 10 else 14) * math.cos(pitch)))
		for i = 1, count do
			local yaw = math.pi * 2 * (i + (row % 2) / 2) / count
			local tile = part({
				Name = "Tile", Size = Vector3.new(0.72, 0.6, 0.12), Reflectance = 0.5, Material = Enum.Material.SmoothPlastic,
				Color = if (row + i) % 3 == 0 then Color3.fromRGB(255, 190, 240) else Color3.fromRGB(225, 230, 255),
				CFrame = CFrame.new(ballAt) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, -BALL_RADIUS),
			}, core)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = core, tile
			weld.Parent = tile
			tile.Anchored = false
			tile.Massless = true
		end
	end
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color, glow.Brightness, glow.Range = COLORS[1], 1.5, 26
	glow.Parent = core
	ball = core
end

local function buildBeams(parent: Instance)
	local count = if light() then 4 else 6
	local core = ball :: BasePart
	for i = 1, count do
		local pool = part({
			Name = "Pool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.08, 5.5, 5.5), Material = Enum.Material.Neon, Transparency = 0.55,
			CFrame = CFrame.new(groundAt) * CFrame.Angles(0, 0, math.pi / 2),
		}, parent)
		local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
		top.Parent = workspace.Terrain -- not on the ball: that one turns
		top.WorldPosition = core.Position
		foot.Parent = pool
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = top, foot
		beam.Width0, beam.Width1 = 0.5, 5.5
		beam.FaceCamera = true
		beam.LightEmission, beam.LightInfluence = 0.8, 0
		beam.Transparency = NumberSequence.new(0.55, 0.85)
		beam.Segments = 2
		beam.Parent = pool
		table.insert(lights, { top = top, foot = foot, beam = beam, pool = pool, offset = (i - 1) / count })
	end
end

local function buildDancers(parent: Instance, def, mine: number)
	if not NpcKit.LoadLooks() or mine ~= token or parent.Parent == nil then
		return
	end
	local rng = Random.new(workspace:GetAttribute("EventPhaseEndsAt") or 1) -- about the same dancers for everyone
	local count = if light() then def.dancersReduced else def.dancers
	for i = 1, count do
		local body = NpcKit.MakeBody(NpcKit.ExtraPerson(rng, ParkLife.ExtraLooks, nil))
		if body then
			local angle = math.pi * 2 * i / count
			local feet = floorAt(groundAt + Vector3.new(math.cos(angle) * DANCE_RADIUS, 0, math.sin(angle) * DANCE_RADIUS))
			local look = Vector3.new(math.cos(angle), 0, math.sin(angle)) -- outwards, to the people watching
			body.model:PivotTo(CFrame.lookAlong(feet + Vector3.new(0, body.rootOffset, 0), look))
			body.model.Parent = parent
			local dance = Instance.new("Animation")
			dance.AnimationId = DANCES[(i - 1) % #DANCES + 1]
			local track = body.animator:LoadAnimation(dance)
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.3)
			track.TimePosition = rng:NextNumber(0, 1)
		end
		task.wait(0.1) -- one body at a time: no hitch when the music starts
		if mine ~= token or parent.Parent == nil then
			return
		end
	end
end

-- ===== Showing =====

local function clear()
	token += 1
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for _, l in lights do
		l.top:Destroy()
	end
	lights = {}
	ball = nil
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function step()
	local camera = workspace.CurrentCamera
	local core = ball
	if core == nil or camera == nil or (camera.CFrame.Position - groundAt).Magnitude > MOVE_RANGE then
		return
	end
	local t = workspace:GetServerTimeNow() % 3600 -- shared clock: friends see the same colours
	if not calm() then
		core.CFrame = CFrame.new(core.Position) * CFrame.Angles(0, t * 0.5, 0)
	end
	local glow = core:FindFirstChild("Glow") :: PointLight?
	if glow then
		glow.Color = colorAt(t, 0)
	end
	for _, l in lights do
		local angle = math.pi * 2 * l.offset + t * 0.35
		local radius = BEAM_RADIUS * (0.75 + 0.25 * math.sin(t * 0.5 + l.offset * 12))
		local color = colorAt(t, l.offset * #COLORS)
		l.pool.CFrame = CFrame.new(groundAt + Vector3.new(math.cos(angle) * radius, 0.1, math.sin(angle) * radius)) * CFrame.Angles(0, 0, math.pi / 2)
		l.pool.Color = color
		l.beam.Color = ColorSequence.new(color)
	end
end

-- Builds the ball high up and lets it sink into place.
local function ensureBall(def)
	if folder then
		return
	end
	groundAt = floorAt(def.stage)
	ballAt = groundAt + Vector3.new(0, BALL_HEIGHT, 0)
	local f = Instance.new("Folder")
	f.Name = "DiscoFeverShow"
	f.Parent = workspace
	folder = f
	buildBall(f)
	local core = ball :: BasePart
	core.CFrame = CFrame.new(ballAt + Vector3.new(0, 30, 0))
	TweenService:Create(core, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = ballAt }):Play()
	connection = RunService.Heartbeat:Connect(step)
	log("ball up at", groundAt)
end

local shown = "" -- what is on now: "" | "ball" | "party"
local function refresh()
	local id, phase = workspace:GetAttribute("EventId"), workspace:GetAttribute("EventPhase")
	local def = if type(id) == "string" then Events.List[id] else nil
	local want = if def == nil or def.kind ~= "Disco" then "" elseif phase == "Active" then "party" elseif phase == "Warning" then "ball" else ""
	if want == shown then
		return
	end
	shown = want
	if want == "" then
		clear()
		return
	end
	ensureBall(def)
	if want == "party" then
		token += 1
		local mine = token
		task.delay(if (ball :: BasePart).Position.Y > ballAt.Y + 1 then 3 else 0, function() -- joined mid-event: wait for the ball
			if mine ~= token or folder == nil then
				return
			end
			if not calm() then
				buildBeams(folder)
			end
			buildDancers(folder, def, mine)
		end)
	end
end

function DiscoController.Init() end

function DiscoController.Start()
	for _, name in { "EventId", "EventPhase" } do
		workspace:GetAttributeChangedSignal(name):Connect(function()
			task.defer(refresh) -- after both attributes are in
		end)
	end
	ClientState.OnChanged("settings.reduceEffects", function()
		clear()
		shown = ""
		refresh()
	end)
	refresh()
	log("ready")
end

return DiscoController
