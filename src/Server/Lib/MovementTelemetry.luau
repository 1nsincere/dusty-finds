-- MovementTelemetry.luau
-- Server-only advisory counters for coherent horizontal movement windows.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Monetization = require(game.ReplicatedStorage.Shared.Config.Monetization)

local SAMPLE_PERIOD = 0.25
local WINDOW = 2
local MAX_GAP = 0.75
local DESTINATION_RADIUS = 12
local DESTINATION_TTL = 1
local DEFAULT_SPEED = 26
local counts = { sustainedSpeed = 0, unclassifiedJump = 0 }
local tracks = setmetatable({}, { __mode = "k" })
local destinations = setmetatable({}, { __mode = "k" })
local Telemetry = {}
local started = false

local function horizontal(a, b)
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

function Telemetry.MarkDestination(character: Model, target: Vector3)
	destinations[character] = {position = target, expires = os.clock() + DESTINATION_TTL}
end

local function increment(key, studio)
	counts[key] += 1
	if studio then print("[MovementTelemetry]", key, counts[key]) end
end

function Telemetry.GetCounts()
	return table.clone(counts)
end

-- The caller supplies server-observed mode and state. Neither position nor identity is logged.
function Telemetry.Observe(character, position, now, speed, excluded, studio)
	if excluded then
		tracks[character] = nil
		return
	end
	local destination = destinations[character]
	if destination then
		if now > destination.expires then
			destinations[character] = nil
		elseif (position - destination.position).Magnitude <= DESTINATION_RADIUS then
			destinations[character] = nil
			tracks[character] = nil
		end
	end
	local track = tracks[character]
	if not track or now <= track.lastTime or now - track.lastTime > MAX_GAP or track.speed ~= speed then
		tracks[character] = {position = position, time = now, last = position, lastTime = now, speed = speed, strikes = 0}
		return
	end
	local elapsed = now - track.lastTime
	-- Large single discontinuities have ambiguous sources (e.g. a local preview pivot or an admin relocation).
	if horizontal(position, track.last) > math.max(32, 1.25 * speed * elapsed + 8) then
		increment("unclassifiedJump", studio)
		tracks[character] = {position = position, time = now, last = position, lastTime = now, speed = speed, strikes = 0}
		return
	end
	track.last, track.lastTime = position, now
	local window = now - track.time
	if window >= WINDOW then
		if horizontal(position, track.position) > 1.25 * speed * window + 8 then
			track.strikes += 1
			if track.strikes == 2 then increment("sustainedSpeed", studio) end
		else
			track.strikes = 0
		end
		track.position, track.time = position, now
	end
end

function Telemetry.Start()
	if started then return end
	started = true
	local studio = RunService:IsStudio()
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < SAMPLE_PERIOD then return end
		last = now
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid and root and root:IsA("BasePart") then
				local ride = Monetization.BY_PASS[player:GetAttribute("DF_Ride") or ""]
				local rideSpeed = ride and ride.kind == "Ride" and ride.ride and ride.ride.speed
				local budget = math.max(DEFAULT_SPEED, if type(rideSpeed) == "number" then rideSpeed else 0)
				local excluded = humanoid.Health <= 0 or humanoid.Sit or humanoid.SeatPart ~= nil
					or root.Anchored or humanoid.WalkSpeed == 0
					or humanoid.WalkSpeed > budget or player:GetAttribute("AdminFlying") == true
				Telemetry.Observe(character, root.Position, now, budget, excluded, studio)
			end
		end
	end)
end

return Telemetry
