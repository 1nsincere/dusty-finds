-- ShootingStars.luau (ServerScriptService.Server.Events.ShootingStars)
-- Purpose: what the Shooting Stars mini event puts in the WORLD (docs/11_Mini_Events_Plan.md §5c): a glowing star that streaks
-- down from the sky at an angle, lands near a spot, bobs and spins until someone runs through it (server Touched) or it fades.
-- Who catches it, and the golden charm it gives, is decided by EventService.CatchStar (this module only checks the player is
-- really there). Owner: Dev 3 (Sean). Depends on: Lib.Validate. Used by EventService only (not a service: no Init/Start).
-- Everything lives in Workspace.EventProps.ShootingStars (never inside Workspace.Environment) and is removed at the end.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Validate = require(script.Parent.Parent.Lib.Validate)

local ShootingStars = {}

local STAR_COLOR = Color3.fromRGB(255, 226, 120)
local STAR_SIZE = 2.2
local HOVER = 2.6 -- studs above the ground it floats at (chest height, easy to run through)
local FROM_HEIGHT = 90 -- where it streaks in from
-- A light column over every landed star (Sean 2026-12-06: players far away could not see where the stars were)
local BEAM_HEIGHT = 150
local BEAM_WIDTH = 1.2

local stars: { [number]: Part } = {}

local function folder(): Folder
	local props = workspace:FindFirstChild("EventProps")
	if props == nil then
		props = Instance.new("Folder")
		props.Name = "EventProps"
		props.Parent = workspace
	end
	local f = props:FindFirstChild("ShootingStars")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "ShootingStars"
		f.Parent = props
	end
	return f :: Folder
end

-- The ground under `pos` (the spots are checked open ground; a scattered point may land on a step or a bench).
local function groundAt(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder() }
	local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else pos
end

-- A star falls in at `pos` (near the ground) and can be caught once it has landed. onCatch(player, id) asks EventService.
function ShootingStars.Spawn(id: number, pos: Vector3, def, onCatch: (Player, number) -> ())
	ShootingStars.Remove(id)
	local ground = groundAt(pos)
	local rest = CFrame.new(ground + Vector3.new(0, HOVER, 0))
	local star = Instance.new("Part")
	star.Name = "Star" .. id
	star.Shape = Enum.PartType.Ball
	star.Size = Vector3.new(STAR_SIZE, STAR_SIZE, STAR_SIZE)
	star.Color = STAR_COLOR
	star.Material = Enum.Material.Neon -- one small glowing ball at a time is fine (no Neon pile-up)
	star.Anchored = true
	star.CanCollide = false
	star.CanQuery = false
	star.CanTouch = false -- on once it has landed
	star.CastShadow = false
	star.CFrame = rest * CFrame.new(-FROM_HEIGHT * 0.5, FROM_HEIGHT, 0) -- comes in at an angle, like a shooting star
	local light = Instance.new("PointLight")
	light.Color = STAR_COLOR
	light.Brightness = 2
	light.Range = 16
	light.Parent = star
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = STAR_COLOR
	sparkles.Parent = star
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.6, 0)
	a0.Parent = star
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.6, 0)
	a1.Parent = star
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(STAR_COLOR)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.6
	trail.LightEmission = 1
	trail.Parent = star
	-- the star and its light column live in one small model, always sent to every player (the place streams in)
	local holder = Instance.new("Model")
	holder.Name = "Star" .. id
	holder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	star.Parent = holder
	holder.Parent = folder()
	stars[id] = star

	star.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player == nil or not Validate.withinDistance(player, star, (def.catchStuds or 7) + 3) then
			return
		end
		onCatch(player, id)
	end)

	local fall = TweenService:Create(star, TweenInfo.new(def.fallSeconds or 1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = rest })
	fall.Completed:Once(function()
		if star.Parent == nil then
			return
		end
		star.CanTouch = true
		-- the light column shows once it has landed (it marks where to run)
		local beam = Instance.new("Part")
		beam.Name = "Beam"
		beam.Size = Vector3.new(BEAM_WIDTH, BEAM_HEIGHT, BEAM_WIDTH)
		beam.CFrame = CFrame.new(ground + Vector3.new(0, BEAM_HEIGHT / 2, 0))
		beam.Color = STAR_COLOR
		beam.Material = Enum.Material.Neon
		beam.Transparency = 0.5
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Parent = holder
		-- bob up and down so it reads as "alive" (the server's CFrame tween replicates to everyone)
		local bob = TweenService:Create(star, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = rest * CFrame.new(0, 0.8, 0) })
		bob:Play()
	end)
	fall:Play()
end

-- A star was caught or faded: it disappears.
function ShootingStars.Remove(id: number)
	local star = stars[id]
	stars[id] = nil
	if star then
		local holder = star.Parent
		star:Destroy()
		if holder and holder:IsA("Model") then
			holder:Destroy() -- its light column goes with it
		end
	end
end

-- The event ended (or the server started): every star goes.
function ShootingStars.Clear()
	for id in table.clone(stars) do
		ShootingStars.Remove(id)
	end
	local props = workspace:FindFirstChild("EventProps")
	local f = props and props:FindFirstChild("ShootingStars")
	if f then
		f:ClearAllChildren()
	end
end

return ShootingStars
