-- PhotoSpotController.luau (StarterPlayerScripts.Client.Controllers.PhotoSpotController)
-- Purpose: makes the photo spots playable (docs/33 Q5, the part that needs no saving). Every Model with the attribute
--   PhotoSpot = true gets a local "📸 Picture!" prompt; pressing it frames you with the landmark for a few seconds (HUD hidden,
--   shutter flash, a wave), so the player can take a screenshot. Client only: no remote, nothing saved, nobody else is affected.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: SoundController ("click"), the PhotoSpot models placed in the remap
--   (Remap.Q4_Spots.PhotoSpot_N frames: PostL / PostR / TopBeam; other spots like the Fiat or the hill frame use a generic shot).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local PhotoSpotController = {}
local DEBUG = RunService:IsStudio()

local SHOT_SECONDS = 3.5 -- how long the framed shot stays (enough to press the screenshot key)
local CAMERA_DISTANCE = 11
local PROMPT_DISTANCE = 10

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local hooked: { [Instance]: boolean } = {}
local busy = false

local function log(...)
	if DEBUG then
		print("[PhotoSpotController]", ...)
	end
end

-- how far the camera can sit from `target` along `dir` before something solid is in the way
local function clearDistance(target: Vector3, dir: Vector3, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(target, dir * CAMERA_DISTANCE, params)
	return if hit then (hit.Position - target).Magnitude - 0.8 else CAMERA_DISTANCE
end

-- where the camera goes: in front of a frame (looking back through it at you), or beside you for other landmarks.
-- A few directions are tried and the one with the clearest view wins (spots stand next to trees, statues, stalls...).
local function shotFor(spot: Model, root: BasePart, character: Model): CFrame
	local l, r = spot:FindFirstChild("PostL"), spot:FindFirstChild("PostR")
	local cf = spot:GetBoundingBox()
	local target, dirs
	if l and r and l:IsA("BasePart") and r:IsA("BasePart") and ((r.Position - l.Position) * Vector3.new(1, 0, 1)).Magnitude > 0.1 then
		local across = ((r.Position - l.Position) * Vector3.new(1, 0, 1)).Unit
		local normal = across:Cross(Vector3.yAxis)
		local center = (l.Position + r.Position) / 2
		target = (center + root.Position) / 2 + Vector3.new(0, 0.5, 0)
		-- best first: the far side from the player (seen through the frame), then the near side, then slightly angled
		local side = if (root.Position - center):Dot(normal) > 0 then -1 else 1
		dirs = { normal * side, -normal * side, (normal * side + across * 0.5).Unit, (normal * side - across * 0.5).Unit }
	else
		local away = (root.Position - cf.Position) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		local sideways = away:Cross(Vector3.yAxis)
		target = (cf.Position + root.Position) / 2
		dirs = { (away + sideways * 0.4).Unit, (away - sideways * 0.4).Unit, away, sideways, -sideways }
	end
	local bestDir, bestDist = dirs[1], -1
	for _, dir in dirs do
		local d = clearDistance(target, (dir + Vector3.new(0, 0.15, 0)).Unit, { character, spot })
		if d > bestDist + 0.5 then
			bestDir, bestDist = dir, d
		end
		if d >= CAMERA_DISTANCE then
			break
		end
	end
	local dist = math.clamp(bestDist, 4, CAMERA_DISTANCE)
	local eye = target + (bestDir + Vector3.new(0, 0.15, 0)).Unit * dist + Vector3.new(0, 1, 0)
	return CFrame.lookAt(eye, target)
end

local function takePicture(spot: Model)
	if busy then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	busy = true
	local camera = workspace.CurrentCamera
	local shot = shotFor(spot, root, character :: Model)
	-- face the camera for the picture (the player usually walks in with their back to it)
	local eye = shot.Position
	root.CFrame = CFrame.lookAt(root.Position, Vector3.new(eye.X, root.Position.Y, eye.Z))
	-- hide every other screen while the shot is up (remember exactly which were on)
	local gui = player:WaitForChild("PlayerGui")
	local hidden = {}
	for _, screen in gui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen.Name ~= "PhotoFlash" then
			screen.Enabled = false
			table.insert(hidden, screen)
		end
	end
	local flashGui = Instance.new("ScreenGui")
	flashGui.Name = "PhotoFlash"
	flashGui.IgnoreGuiInset = true
	flashGui.DisplayOrder = 100
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = flashGui
	local caption = Instance.new("TextLabel")
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -24)
	caption.Size = UDim2.fromOffset(420, 32)
	caption.BackgroundTransparency = 1
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.TextStrokeTransparency = 0.4
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = 18
	caption.Text = "📸 Smile! Screenshot time"
	caption.Parent = flashGui
	flashGui.Parent = gui

	-- the camera holds the shot every frame, bound after every other camera script (menu, camera walls) so it wins
	RunService:BindToRenderStep("DF_PhotoShot", Enum.RenderPriority.Last.Value + 50, function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = shot
	end)
	pcall(function()
		humanoid:PlayEmote("wave")
	end)
	task.wait(0.6)
	local sound = others.SoundController
	if sound then
		sound.Play("click")
	end
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	log("picture at", spot.Name)
	task.wait(SHOT_SECONDS)
	RunService:UnbindFromRenderStep("DF_PhotoShot")
	camera.CameraType = Enum.CameraType.Custom
	flashGui:Destroy()
	for _, screen in hidden do
		if screen.Parent then
			screen.Enabled = true
		end
	end
	busy = false
end

local function hook(spot: Instance)
	if hooked[spot] or not spot:IsA("Model") or spot:GetAttribute("PhotoSpot") ~= true then
		return
	end
	local anchor = spot.PrimaryPart or spot:FindFirstChild("Sill") or spot:FindFirstChildWhichIsA("BasePart", true)
	if not (anchor and anchor:IsA("BasePart")) then
		return
	end
	hooked[spot] = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PhotoPrompt"
	prompt.ActionText = "Picture!"
	prompt.ObjectText = "📸 Photo spot"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function()
		task.spawn(takePicture, spot)
	end)
	spot.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			hooked[spot] = nil -- streamed out: hooked again when it streams back in
		end
	end)
end

function PhotoSpotController.Init(controllers)
	others = controllers
end

function PhotoSpotController.Start()
	-- the spots stream in and out: hook what is here now, and anything that arrives later
	task.spawn(function()
		local n = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("Model") then
				hook(d)
			end
			n += 1
			if n % 4000 == 0 then
				task.wait()
			end
		end
		log("ready")
	end)
	-- with streaming a spot Model can arrive before its parts: try again whenever one of its parts streams in
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			hook(d)
		elseif d:IsA("BasePart") and d.Parent and d.Parent:IsA("Model") then
			hook(d.Parent)
		end
	end)
end

return PhotoSpotController
