-- PhoneCameraController.luau (StarterPlayerScripts.Client.Controllers.PhoneCameraController)
-- Purpose: the Selfie Camera gear (Config.Gears.Camera, a 49 R$ pass). While I hold the phone, my view becomes a phone camera
--   that follows me live: Selfie (in front of me, facing me: walking, jumps and emotes stay in frame) or Rear (in front of me,
--   looking where I look, like a phone's back camera). On-screen Flip and Snap buttons (big enough for a thumb), keys V and C.
--   Snap = a flash and a photo frame for a moment (Roblox doesn't let a game save pictures; the player's own screenshot does).
--   Putting the phone away, dying, respawning, sitting (jeepney, tricycle, a bench) or a cutscene gives the normal camera back.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Gears (Camera numbers), Shared.Config.UiSkin (fonts). GearService (server)
--   gives the Tool, tagged with the attribute DF_Gear = "Camera". No remote: the view is mine alone, nothing is sent.
-- How it keeps Roblox's camera working: Roblox's CameraModule keeps running (mouse / touch drag still turns it, shift lock
--   still works). Each frame I put its own CFrame back before it and the controls read it (RESTORE_STEP), then draw the phone view
--   on top after it (VIEW_STEP). So walking stays relative to the normal camera and the view never fights it.
-- Selfie controls are mirrored left / right (Config mirrorSelfie, user 2026-12-12): the selfie camera faces me, so without it D
--   would walk me to screen-left. Done by wrapping the PlayerModule's ControlModule.moveFunction (Roblox's own hook for this),
--   only while the selfie view is on; Rear and the normal camera are never touched. If that hook is missing, a warning and no mirror.
-- Face tracking: Roblox's optional "use my camera to animate my avatar" moves the avatar's face by itself. This controller
--   never hides or moves the head, and the selfie frames the face, so it shows when a player has it on. Nothing needs it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gears = require(Shared:WaitForChild("Config"):WaitForChild("Gears"))
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))

local PhoneCameraController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local GEAR_ATTRIBUTE = "DF_Gear" -- same name as GearService.ATTRIBUTE
local GEAR_ID = "Camera"
local CAM = Gears.BY_ID.Camera.camera
local RESTORE_STEP = "DF_PhoneCamRestore"
local VIEW_STEP = "DF_PhoneCamView"
-- before the controls read the camera (Input) so walking stays relative to Roblox's normal camera
local RESTORE_PRIORITY = Enum.RenderPriority.Input.Value - 1
-- after Roblox's camera (Camera) and CameraWallController (Camera + 1)
local VIEW_PRIORITY = Enum.RenderPriority.Camera.Value + 3
local JUMP_CUT = 40 -- studs: a teleport (Travel, My Shop) cuts straight to the new place instead of sweeping across the map

local player = Players.LocalPlayer

local active = false -- the phone is out (held)
local viewing = false -- the phone view is on screen right now (false while seated, dead or in a cutscene)
local mode: string = CAM.startMode == "Rear" and "Rear" or "Selfie"
local tool: Tool? = nil
local moduleCFrame: CFrame? = nil -- where Roblox's own camera wanted to be this frame (put back before it runs next frame)
local yaw = Vector3.new(0, 0, -1) -- the flat direction of Roblox's camera (where "forward" is)
local smoothPos: Vector3? = nil
local smoothTarget: Vector3? = nil
local lastHead: Vector3? = nil
local cutNext = true -- skip the smoothing on the next frame (just started, flipped, teleported)
local zoomWas: number? = nil
local lastSnap = 0
local shownTip = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true -- only solid things stop the camera (invisible shop walls are solid; decor isn't)

local gui: ScreenGui? = nil
local ui: { [string]: GuiObject } = {}
local characterConnections: { RBXScriptConnection } = {}

local function log(...)
	if DEBUG then
		print("[PhoneCameraController]", ...)
	end
end

local function isPhone(child: Instance): boolean
	return child:IsA("Tool") and child:GetAttribute(GEAR_ATTRIBUTE) == GEAR_ID
end

-- ===== On-screen parts: corner marks, mode label, Flip and Snap buttons, flash and photo frame =====

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for key, value in props do
		(inst :: any)[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function round(parent: Instance)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
end

local flip: () -> ()
local snap: () -> ()

local function buildGui(): ScreenGui
	local screen = make("ScreenGui", {
		Name = "PhoneCameraGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	-- the viewfinder: four white corner marks, like a phone camera screen (they never catch a tap)
	local finder = make("Frame", { Name = "Viewfinder", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Active = false }, screen)
	local inset, long, thick = 24, 34, 4
	for _, corner in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local x, y = corner[1], corner[2]
		local anchor = Vector2.new(x, y)
		local pos = UDim2.new(x, if x == 0 then inset else -inset, y, if y == 0 then inset + 40 else -inset - 40)
		make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.15, BorderSizePixel = 0,
			AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(long, thick) }, finder)
		make("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.15, BorderSizePixel = 0,
			AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(thick, long) }, finder)
	end
	-- the mode pill at the top: "● SELFIE" / "● REAR"
	local pill = make("TextLabel", {
		Name = "Mode", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(150, 32),
		BackgroundColor3 = Color3.fromRGB(20, 20, 24), BackgroundTransparency = 0.35, TextColor3 = Color3.new(1, 1, 1),
		FontFace = Skin.FONT_TEXT, TextSize = 18, Text = "",
	}, finder)
	round(pill)
	ui.Mode = pill

	-- the buttons: Flip on the left, Snap in the middle (above the hotbar, clear of the phone thumbstick and jump button)
	local bar = make("Frame", {
		Name = "Buttons", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -CAM.buttonsLift),
		Size = UDim2.fromOffset(250, 84), BackgroundTransparency = 1,
	}, screen)
	ui.Buttons = bar
	local keys = UserInputService.KeyboardEnabled
	local flipButton = make("TextButton", {
		Name = "Flip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -86, 0.5, 0), Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(20, 20, 24), BackgroundTransparency = 0.25, TextColor3 = Color3.new(1, 1, 1),
		FontFace = Skin.FONT_TEXT, TextSize = 28, Text = "🔄", AutoButtonColor = true,
	}, bar)
	round(flipButton)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Transparency = 0.3 }, flipButton)
	make("TextLabel", {
		Name = "Label", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(90, 18),
		BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4, FontFace = Skin.FONT_TEXT,
		TextSize = 14, Text = if keys then "Flip (V)" else "Flip",
	}, flipButton)
	local snapButton = make("TextButton", {
		Name = "Snap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(80, 80),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.05, TextColor3 = Color3.fromRGB(20, 20, 24),
		FontFace = Skin.FONT_TEXT, TextSize = 32, Text = "📸", AutoButtonColor = true,
	}, bar)
	round(snapButton)
	make("UIStroke", { Color = Color3.fromRGB(255, 138, 61), Thickness = 4 }, snapButton)
	make("TextLabel", {
		Name = "Label", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(90, 18),
		BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4, FontFace = Skin.FONT_TEXT,
		TextSize = 14, Text = if keys then "Snap (C)" else "Snap",
	}, snapButton)
	flipButton.Activated:Connect(function()
		flip()
	end)
	snapButton.Activated:Connect(function()
		snap()
	end)

	-- the photo frame: a white border with a caption strip, shown for a moment after a snap
	local photo = make("Frame", {
		Name = "PhotoFrame", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromScale(0.62, 0.62),
		BackgroundTransparency = 1, Visible = false, ZIndex = 5,
	}, screen)
	make("UIStroke", { Name = "Edge", Color = Color3.new(1, 1, 1), Thickness = 10 }, photo)
	local caption = make("TextLabel", {
		Name = "Caption", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.new(1, 20, 0, 44),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, TextColor3 = Color3.fromRGB(40, 32, 28), FontFace = Skin.FONT_TITLE,
		TextSize = 22, Text = "📸 Snap!", ZIndex = 5,
	}, photo)
	ui.Photo = photo
	ui.Caption = caption

	-- the flash: a white screen that fades out
	ui.Flash = make("Frame", {
		Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 10, Active = false,
	}, screen)
	return screen
end

local function updateModeLabel()
	local pill = ui.Mode :: TextLabel?
	if pill then
		pill.Text = if mode == "Selfie" then "● SELFIE" else "● REAR"
	end
end

local function showGui(on: boolean)
	if on and gui == nil then
		gui = buildGui()
	end
	if gui then
		gui.Enabled = on
	end
	if on then
		updateModeLabel()
	end
end

-- ===== The view =====

-- The phone itself would block the view (the camera IS the phone), so only I don't see it; everyone else still does.
local function hidePhone(hidden: boolean)
	local held = tool
	if held == nil then
		return
	end
	for _, part in held:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

local function setViewing(on: boolean)
	if viewing == on then
		return
	end
	viewing = on
	cutNext = true
	showGui(on)
	if not on then
		hidePhone(false)
		-- hand Roblox's camera its own place back, so the normal view starts where it was (not from the selfie side)
		local camera = workspace.CurrentCamera
		if camera and moduleCFrame and camera.CameraType == Enum.CameraType.Custom then
			camera.CFrame = moduleCFrame
		end
	end
	log(if on then `view on ({mode})` else "view off")
end

local function restoreStep()
	-- put Roblox's own camera back before the controls and the CameraModule read it, so neither ever sees the phone view
	local camera = workspace.CurrentCamera
	if viewing and moduleCFrame and camera and camera.CameraType == Enum.CameraType.Custom then
		camera.CFrame = moduleCFrame
	end
end

local stop: () -> ()

local function viewStep(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local held = tool
	if camera == nil or character == nil or humanoid == nil or held == nil or held.Parent ~= character or humanoid.Health <= 0 then
		stop() -- put away, dropped, dead or gone: the normal camera comes back
		return
	end
	-- a cutscene, the cashier or another script has the camera: leave it alone until it gives it back
	if camera.CameraType ~= Enum.CameraType.Custom then
		moduleCFrame = nil
		setViewing(false)
		return
	end
	moduleCFrame = camera.CFrame
	local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
	-- seated (jeepney, tricycle, a bench): the normal camera while you sit, the phone view again when you stand
	if humanoid.SeatPart ~= nil or not (head and head:IsA("BasePart")) then
		setViewing(false)
		return
	end
	setViewing(true)
	hidePhone(true)

	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.05 then
		yaw = flat.Unit
	end
	local headPos = (head :: BasePart).Position
	if lastHead and (headPos - lastHead).Magnitude > JUMP_CUT then
		cutNext = true -- teleported: no sweep across the map
	end
	lastHead = headPos

	local desired: Vector3
	local target: Vector3
	if mode == "Selfie" then
		-- in front of me, a little high, looking back at my face (walking forward walks toward the phone)
		desired = headPos + yaw * CAM.selfieDistance + Vector3.yAxis * CAM.selfieHeight
		target = headPos + Vector3.yAxis * CAM.selfieAim
	else
		-- where the phone is, looking where the normal camera looks (up / down too)
		desired = headPos + yaw * CAM.rearForward + Vector3.yAxis * CAM.rearHeight
		target = desired + look * 20
	end
	-- a solid wall between my head and the phone: the phone stops in front of it
	rayParams.FilterDescendantsInstances = { character }
	local reach = desired - headPos
	if reach.Magnitude > 0.01 then
		local hit = workspace:Raycast(headPos, reach, rayParams)
		if hit then
			desired = hit.Position - reach.Unit * CAM.wallGap
		end
	end
	local blend = if cutNext or smoothPos == nil or smoothTarget == nil then 1 else 1 - math.exp(-CAM.follow * dt)
	cutNext = false
	smoothPos = if smoothPos then smoothPos:Lerp(desired, blend) else desired
	smoothTarget = if smoothTarget then smoothTarget:Lerp(target, blend) else target
	local from, to = smoothPos :: Vector3, smoothTarget :: Vector3
	if (to - from).Magnitude > 0.01 then
		camera.CFrame = CFrame.lookAt(from, to)
	end
end

-- ===== Flip and Snap =====

flip = function()
	if not viewing then
		return
	end
	mode = if mode == "Selfie" then "Rear" else "Selfie"
	cutNext = true -- a phone flip cuts, it doesn't swing round the head
	updateModeLabel()
	local flash = ui.Flash :: Frame?
	if flash then
		flash.BackgroundColor3 = Color3.new(0, 0, 0)
		flash.BackgroundTransparency = 0.2
		TweenService:Create(flash, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
	end
	log("flip:", mode)
end

snap = function()
	if not viewing or os.clock() - lastSnap < CAM.snapCooldown then
		return
	end
	lastSnap = os.clock()
	local flash = ui.Flash :: Frame?
	local photo = ui.Photo :: Frame?
	local buttons = ui.Buttons
	if flash then
		flash.BackgroundColor3 = Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 0
		TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end
	if buttons then
		buttons.Visible = false -- a clean picture: the buttons step aside while the frame shows
	end
	if photo then
		local caption = ui.Caption :: TextLabel
		caption.Text = if shownTip then "📸 Snap!" else "📸 Snap! Keep it with a screenshot"
		shownTip = true
		photo.Visible = true
		local edge = photo:FindFirstChild("Edge") :: UIStroke?
		if edge then
			edge.Transparency = 0
		end
		caption.BackgroundTransparency, caption.TextTransparency = 0, 0
	end
	log("snap")
	task.delay(1.6, function()
		if photo then
			local edge = photo:FindFirstChild("Edge") :: UIStroke?
			local caption = ui.Caption :: TextLabel
			local fade = TweenInfo.new(0.3)
			if edge then
				TweenService:Create(edge, fade, { Transparency = 1 }):Play()
			end
			TweenService:Create(caption, fade, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.delay(0.3, function()
				if os.clock() - lastSnap >= 1.8 then -- a newer snap keeps its frame up
					photo.Visible = false
				end
			end)
		end
		if buttons and os.clock() - lastSnap >= 1.5 then
			buttons.Visible = true
		end
	end)
end

-- ===== Mirrored selfie controls =====

-- Wraps Roblox's ControlModule.moveFunction once. It is called every frame with the move input in camera space (X = right)
-- when `relative` is true; in selfie I flip X so left / right match the screen. Everything else passes through unchanged.
local function installMirror()
	if CAM.mirrorSelfie ~= true then
		return
	end
	local ok, controls = pcall(function()
		local scripts = player:WaitForChild("PlayerScripts", 10)
		local module = scripts and scripts:WaitForChild("PlayerModule", 10)
		return if module and module:IsA("ModuleScript") then (require(module) :: any):GetControls() else nil
	end)
	if not ok or type(controls) ~= "table" or type(controls.moveFunction) ~= "function" then
		warn("[PhoneCameraController] can't mirror selfie controls (no PlayerModule moveFunction); selfie left / right stay as they are")
		return
	end
	local original = controls.moveFunction
	controls.moveFunction = function(who, direction, relative, ...)
		if relative and viewing and mode == "Selfie" and typeof(direction) == "Vector3" then
			direction = Vector3.new(-direction.X, direction.Y, direction.Z)
		end
		return original(who, direction, relative, ...)
	end
	log("selfie controls mirrored")
end

-- ===== Taking the phone out / putting it away =====

local function start(phone: Tool)
	if active and tool == phone then
		return
	end
	if active then
		stop()
	end
	active = true
	tool = phone
	mode = if CAM.startMode == "Rear" then "Rear" else "Selfie"
	smoothPos, smoothTarget, lastHead, moduleCFrame = nil, nil, nil, nil
	cutNext = true
	-- no first person while the phone is out: Roblox would fade my own avatar out of the selfie
	zoomWas = player.CameraMinZoomDistance
	if player.CameraMinZoomDistance < CAM.minZoom then
		player.CameraMinZoomDistance = CAM.minZoom
	end
	RunService:BindToRenderStep(RESTORE_STEP, RESTORE_PRIORITY, restoreStep)
	RunService:BindToRenderStep(VIEW_STEP, VIEW_PRIORITY, viewStep)
	log("phone out")
end

stop = function()
	if not active then
		return
	end
	setViewing(false)
	hidePhone(false)
	active = false
	tool = nil
	moduleCFrame = nil
	pcall(function()
		RunService:UnbindFromRenderStep(RESTORE_STEP)
	end)
	pcall(function()
		RunService:UnbindFromRenderStep(VIEW_STEP)
	end)
	if zoomWas ~= nil and player.CameraMinZoomDistance == CAM.minZoom then
		player.CameraMinZoomDistance = zoomWas -- only if nothing else changed it meanwhile
	end
	zoomWas = nil
	if ui.Buttons then
		ui.Buttons.Visible = true
	end
	if ui.Photo then
		ui.Photo.Visible = false
	end
	log("phone away")
end

local function watchCharacter(character: Model)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	stop() -- a new character never starts with the phone out
	table.insert(characterConnections, character.ChildAdded:Connect(function(child)
		if isPhone(child) then
			start(child :: Tool)
		end
	end))
	table.insert(characterConnections, character.ChildRemoved:Connect(function(child)
		if child == tool then
			stop()
		end
	end))
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
	if humanoid and humanoid:IsA("Humanoid") then
		table.insert(characterConnections, humanoid.Died:Connect(stop))
	end
	for _, child in character:GetChildren() do
		if isPhone(child) then
			start(child :: Tool)
		end
	end
end

function PhoneCameraController.IsActive(): boolean
	return viewing
end

function PhoneCameraController.Init(_controllers) end

function PhoneCameraController.Start()
	player.CharacterAdded:Connect(watchCharacter)
	player.CharacterRemoving:Connect(function()
		stop()
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	task.spawn(installMirror)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not viewing then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			flip()
		elseif input.KeyCode == Enum.KeyCode.C then
			snap()
		end
	end)
	log("ready")
end

return PhoneCameraController
