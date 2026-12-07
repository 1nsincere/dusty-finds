-- CornerKeeperController.luau (StarterPlayerScripts.Client.Controllers.CornerKeeperController)
-- Purpose: the market booths' shopkeepers (the Collector's Corner, and the Group Rewards booth's steward since 2026-12-08).
-- A decoration only, drawn on each client: one R15 look from ReplicatedStorage.Assets.Townsfolk (the KeeperSpot's "Look"
-- attribute) standing behind the booth's counter, playing its idle animation while you are near. It can't be clicked and
-- never collides; the counter's prompt still opens the window.
-- Owner: Dev 3 (Sean). Depends on: Workspace.<booth>.KeeperSpot for each booth in BOOTHS (an invisible part; its front faces
-- the hall), ReplicatedStorage.Assets.Townsfolk.
-- If the spot or the look is missing, nothing is drawn and nothing breaks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CornerKeeperController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local IDLE_FALLBACK = "rbxassetid://507766388" -- Roblox default R15 idle (same as TownsfolkController)
local ANIMATE_STUDS = 120 -- the idle only plays when the camera is this close (saves work everywhere else in town)
-- Workspace model -> the keeper's model name
local BOOTHS = {
	CollectorsCorner = "CornerKeeper",
	GroupRewardsBooth = "GroupSteward",
}

local function log(...)
	if DEBUG then
		print("[CornerKeeperController]", ...)
	end
end

-- Same "cheap, harmless copy" rules as the townsfolk: no collisions, no clicks, no name tag, only the root anchored.
local function makeBody(template: Model): (Model?, number)
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		model:Destroy()
		return nil, 0
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Anchored = d == root
			d.CastShadow = d ~= root
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d.Enabled = false
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	model.PrimaryPart = root
	model.WorldPivot = root.CFrame
	if humanoid.HipHeight > 0 then
		return model, humanoid.HipHeight + root.Size.Y / 2
	end
	local cf, size = model:GetBoundingBox()
	return model, root.Position.Y - (cf.Position.Y - size.Y / 2)
end

local function idleAnimation(model: Model): Animation
	local animate = model:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild("idle")
	local found = holder and holder:FindFirstChildWhichIsA("Animation")
	if found then
		return found
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE_FALLBACK
	return animation
end

local function spawnKeeper(spot: BasePart, keeperName: string)
	local looks = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Townsfolk")
	local lookName = spot:GetAttribute("Look")
	local template = looks and type(lookName) == "string" and looks:FindFirstChild(lookName)
	if not (template and template:IsA("Model")) then
		warn("[CornerKeeperController] no look '" .. tostring(lookName) .. "' in Assets.Townsfolk: no shopkeeper")
		return
	end
	local model, rootHeight = makeBody(template)
	if not model then
		warn("[CornerKeeperController] look '" .. tostring(lookName) .. "' has no Humanoid / HumanoidRootPart: no shopkeeper")
		return
	end
	model.Name = keeperName
	-- feet on the spot's top, facing where the spot faces (the hall)
	local feet = spot.Position + Vector3.new(0, spot.Size.Y / 2, 0)
	local rootPos = feet + Vector3.new(0, rootHeight, 0)
	local look = spot.CFrame.LookVector * Vector3.new(1, 0, 1)
	model:PivotTo(CFrame.lookAt(rootPos, rootPos + look))
	model.Parent = workspace

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local ok, track = pcall(function()
		return animator:LoadAnimation(idleAnimation(model))
	end)
	if not ok or not track then
		log("idle animation could not load; standing still")
		return
	end
	track.Looped = true

	local since = 1
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.5 then
			return
		end
		since = 0
		local cam = workspace.CurrentCamera
		local near = cam ~= nil and (cam.CFrame.Position - rootPos).Magnitude <= ANIMATE_STUDS
		if near and not track.IsPlaying then
			track:Play(0.3)
		elseif not near and track.IsPlaying then
			track:Stop(0.3)
		end
	end)
	log("shopkeeper '" .. lookName .. "' standing at", feet)
end

function CornerKeeperController.Init(_controllers) end

function CornerKeeperController.Start()
	for boothName, keeperName in BOOTHS do
		task.spawn(function()
			-- Streaming-safe (Phase 2.1): a booth only exists on the client once it streams in, so keep
			-- retrying instead of giving up. The keeper is created locally and parented to workspace, so it
			-- survives the booth streaming back out: spawn once, then stop.
			while true do
				local booth = workspace:WaitForChild(boothName, 10)
				local spot = booth and booth:WaitForChild("KeeperSpot", 10)
				if spot and spot:IsA("BasePart") then
					spawnKeeper(spot, keeperName)
					return
				end
				log("no Workspace." .. boothName .. ".KeeperSpot yet; retrying until it streams in")
				task.wait(5)
			end
		end)
	end
end

return CornerKeeperController
