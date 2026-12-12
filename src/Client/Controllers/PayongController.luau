-- PayongController.luau (StarterPlayerScripts.Client.Controllers.PayongController)
-- Purpose: the Payong gear's glide (Config.Gears.Payong). While I hold the payong and fall from somewhere high (a bridge, a
--   roof), it opens like a small paraglider: I sink slowly and glide forward, steering with WASD / the thumbstick. No input =
--   I keep drifting forward. It closes when I land, sit, swim, climb, die or put the payong away.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Gears (glide numbers). GearService (server) gives the Tool, tagged with the
--   attribute DF_Gear = "Payong".
-- Client-side on purpose, like Sprint and the rides: Roblox lets each player move their own character, so the server can't
--   do this without lag; the glide speed stays under Sprint (26) so MovementTelemetry never counts it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gears = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Gears"))

local PayongController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

local GEAR_ATTRIBUTE = "DF_Gear" -- same name as GearService.ATTRIBUTE
local GLIDE = Gears.BY_ID.Payong.glide
local SINK_EASE = 6 -- how fast a hard fall slows to the glide speed when it opens (higher = sooner)

local player = Players.LocalPlayer
local fallingFor = 0
local open = false

local function log(...)
	if DEBUG then
		print("[PayongController]", ...)
	end
end

local function holdingPayong(character: Model): boolean
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute(GEAR_ATTRIBUTE) == "Payong" then
			return true
		end
	end
	return false
end

local function setOpen(now: boolean)
	if open ~= now then
		open = now
		log(if now then "open: gliding" else "closed")
	end
end

local function step(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or humanoid.Health <= 0 or humanoid.SeatPart ~= nil or root.Anchored
		or not holdingPayong(character) then
		fallingFor = 0
		setOpen(false)
		return
	end
	local velocity = root.AssemblyLinearVelocity
	if humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
		fallingFor = 0
		setOpen(false) -- landed, swimming, climbing, sitting...
		return
	end
	if not open then
		-- opens only after a moment of real falling, so a jump on flat ground stays a normal jump
		if velocity.Y < -GLIDE.openFallSpeed then
			fallingFor += dt
			if fallingFor >= GLIDE.openAfter then
				setOpen(true)
			end
		else
			fallingFor = 0
		end
		if not open then
			return
		end
	end
	-- where to glide: the movement input (already camera-relative), or straight ahead at a slower drift
	local move = humanoid.MoveDirection
	local flatMove = Vector3.new(move.X, 0, move.Z)
	local target: Vector3
	if flatMove.Magnitude > 0.1 then
		target = flatMove.Unit * GLIDE.glideSpeed
	else
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		target = if flatLook.Magnitude > 0.01 then flatLook.Unit * GLIDE.glideSpeed * GLIDE.idleForward else Vector3.zero
	end
	local turn = 1 - math.exp(-GLIDE.turnRate * dt)
	local flatNow = Vector3.new(velocity.X, 0, velocity.Z)
	local flat = flatNow:Lerp(target, turn)
	-- sink slowly: a fast fall eases down to the glide's fall speed; never pushes you up
	local vy = velocity.Y
	if vy < -GLIDE.fallSpeed then
		vy = vy + (-GLIDE.fallSpeed - vy) * (1 - math.exp(-SINK_EASE * dt))
	end
	root.AssemblyLinearVelocity = Vector3.new(flat.X, vy, flat.Z)
end

function PayongController.IsGliding(): boolean
	return open
end

function PayongController.Init(_controllers) end

function PayongController.Start()
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
	end)
	player.CharacterAdded:Connect(function()
		fallingFor = 0
		setOpen(false)
	end)
	log("ready")
end

return PayongController
