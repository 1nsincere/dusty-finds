-- LostBoxes.luau (ServerScriptService.Server.Events.LostBoxes)
-- Purpose: what the Lost Boxes mini event puts in the WORLD (docs/11_Mini_Events_Plan.md §5b): one box per crate, dropped one
-- at a time by EventService. A light beam marks the spot, the box falls from the sky and bounces down, then a "📦 Lost box!"
-- label (seen from far away) and a server-side Grab ProximityPrompt. Who may take a box, and what they get, is decided by EventService.ClaimLostBox (this module only checks
-- that the player really stands at the box).
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (Crates), Lib.Validate. Used by EventService only (not a service: no Init/Start).
-- Everything lives in Workspace.EventProps.LostBoxes (never inside Workspace.Environment) and is removed when the event ends.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Validate = require(script.Parent.Parent.Lib.Validate)
local Crates = require(ReplicatedStorage.Shared.Config.Crates)

local LostBoxes = {}

local BOX_SIZE = Vector3.new(2.6, 2.2, 2.6)
local BEAM_HEIGHT = 180 -- studs: a glowing light column so the box can be spotted from across town (Sean 2026-12-06: was 40,
-- too short to see over the roofs)
local BEAM_WIDTH = 1.6
local WOOD = Color3.fromRGB(176, 124, 74)
local TAPE = Color3.fromRGB(240, 204, 92)
-- the label colour follows how good the crate is (dearer = rarer colour), so players can spot the best box from afar
local CRATE_COLOR = {
	Starter = Color3.fromRGB(207, 199, 184),
	YardSale = Color3.fromRGB(95, 209, 107),
	FleaMarket = Color3.fromRGB(77, 163, 255),
	AntiqueDealer = Color3.fromRGB(176, 112, 255),
	EstateSale = Color3.fromRGB(255, 200, 58),
}

local GOLD = Color3.fromRGB(255, 215, 64) -- the Golden Box (Config goldenBoxes): gold beam, gold box, sparkles

local models: { [number]: Model } = {}

local function folder(): Folder
	local props = workspace:FindFirstChild("EventProps")
	if props == nil then
		props = Instance.new("Folder")
		props.Name = "EventProps"
		props.Parent = workspace
	end
	local boxes = props:FindFirstChild("LostBoxes")
	if boxes == nil then
		boxes = Instance.new("Folder")
		boxes.Name = "LostBoxes"
		boxes.Parent = props
	end
	return boxes :: Folder
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false -- players walk up to it, never get stuck on it
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function build(box, def, onGrab: (Player, number) -> ()): Model
	local crate = Crates[box.crateId]
	local color = if box.golden then GOLD else (CRATE_COLOR[box.crateId] or TAPE)
	local grabStuds = def.grabStuds or 10
	local model = Instance.new("Model")
	model.Name = "LostBox" .. box.index
	model:SetAttribute("CrateId", box.crateId)
	-- the beam stays put and marks where the box will land (it shows up first, so players can already run there)
	local beam = part(model, "Beam", Vector3.new(BEAM_WIDTH, BEAM_HEIGHT, BEAM_WIDTH), CFrame.new(box.spot + Vector3.new(0, BEAM_HEIGHT / 2, 0)), color, Enum.Material.Neon)
	beam.Transparency = 0.45
	-- always sent to every player, even far away (the place streams in, so a far beam could otherwise be missing)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	beam.CanQuery = false
	-- the box itself is built where it lands, then moved up for the fall (Drop)
	local crateModel = Instance.new("Model")
	crateModel.Name = "Crate"
	crateModel.Parent = model
	local base = CFrame.new(box.spot + Vector3.new(0, BOX_SIZE.Y / 2, 0)) * CFrame.Angles(0, math.rad(box.index * 37), 0)
	local body = part(crateModel, "Box", BOX_SIZE, base, if box.golden then GOLD else WOOD,
		if box.golden then Enum.Material.Metal else Enum.Material.WoodPlanks)
	crateModel.PrimaryPart = body
	model.PrimaryPart = body
	if box.golden then
		model:SetAttribute("Golden", true)
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = GOLD
		sparkles.Parent = body
	end
	part(crateModel, "Tape", Vector3.new(BOX_SIZE.X + 0.05, 0.3, 0.6), base * CFrame.new(0, BOX_SIZE.Y / 2 - 0.1, 0), TAPE, Enum.Material.SmoothPlastic)
	part(crateModel, "Tape2", Vector3.new(0.6, 0.3, BOX_SIZE.Z + 0.05), base * CFrame.new(0, BOX_SIZE.Y / 2 - 0.1, 0), TAPE, Enum.Material.SmoothPlastic)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 1.2
	light.Range = 14
	light.Parent = body

	local label = Instance.new("BillboardGui")
	label.Name = "Label"
	label.Size = UDim2.fromOffset(190, 54)
	label.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	label.AlwaysOnTop = false -- with true it didn't show in the Studio test (2026-11-29); the beam is what you see from far away
	label.MaxDistance = 450
	label.LightInfluence = 0
	label.Parent = body
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.55, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 241, 214)
	title.TextStrokeTransparency = 0.2
	title.Text = if box.golden then "✨ GOLDEN BOX!" else (def.boxLabel or "📦 Lost box!")
	title.Parent = label
	local sub = title:Clone()
	sub.Position = UDim2.fromScale(0, 0.55)
	sub.Size = UDim2.new(1, 0, 0.45, 0)
	sub.TextColor3 = color
	sub.Text = (if def.respectCrateLevel then `{crate.name} · Lv {crate.requiredLevel}+` else crate.name)
		.. (if box.golden then " + Time Capsule" else "")
	sub.Parent = label

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GrabPrompt"
	prompt.ActionText = "Grab"
	prompt.ObjectText = crate.name
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = grabStuds
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- on once it has landed (Drop)
	prompt.Parent = body
	prompt.Triggered:Connect(function(player: Player)
		-- the prompt is server-side; check again that the player is really here, and slow down button mashing
		if not Validate.rateLimit(player, "LostBoxGrab", 2) or not Validate.withinDistance(player, body, grabStuds + 4) then
			return
		end
		onGrab(player, box.index)
	end)

	-- a puff of dust for the landing
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Color = ColorSequence.new(Color3.fromRGB(214, 190, 160))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.6, 1)
	dust.Speed = NumberRange.new(6, 10)
	dust.SpreadAngle = Vector2.new(180, 15)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Parent = body
	model.Parent = folder()
	return model
end

-- One box falls from the sky at its spot (box = EventService's { index, crateId, spot, ... }). It bounces as it lands; the
-- Grab prompt switches on when it is down (EventService also refuses grabs before box.landAt).
function LostBoxes.Drop(box, def, onGrab: (Player, number) -> ())
	LostBoxes.Remove(box.index)
	local model = build(box, def, onGrab)
	models[box.index] = model
	local crateModel = model:FindFirstChild("Crate") :: Model
	local landed = crateModel:GetPivot()
	local height = def.dropHeight or 70
	local fall = def.fallSeconds or 2
	crateModel:PivotTo(landed * CFrame.new(0, height, 0))
	-- tween a number and move the anchored box with it (a Model can't be tweened directly)
	local progress = Instance.new("NumberValue")
	progress.Changed:Connect(function(t: number)
		if crateModel.Parent then
			crateModel:PivotTo(landed * CFrame.new(0, height * (1 - t), 0))
		end
	end)
	local tween = TweenService:Create(progress, TweenInfo.new(fall, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = 1 })
	tween.Completed:Once(function()
		progress:Destroy()
		if crateModel.Parent == nil then
			return -- grabbed or cleared mid-fall
		end
		crateModel:PivotTo(landed)
		local body = crateModel.PrimaryPart
		local prompt = body and body:FindFirstChild("GrabPrompt")
		if prompt then
			prompt.Enabled = true
		end
		local dust = body and body:FindFirstChild("Dust")
		if dust then
			dust:Emit(24)
		end
	end)
	tween:Play()
end

-- A box was grabbed: it disappears.
function LostBoxes.Remove(index: number)
	local model = models[index]
	models[index] = nil
	if model then
		model:Destroy()
	end
end

-- The event ended (or the server started): every lost box goes.
function LostBoxes.Clear()
	for index in table.clone(models) do
		LostBoxes.Remove(index)
	end
	local props = workspace:FindFirstChild("EventProps")
	local boxes = props and props:FindFirstChild("LostBoxes")
	if boxes then
		boxes:ClearAllChildren()
	end
end

return LostBoxes
