-- CheckFavorAddresses.luau: READ-ONLY check that every favor address and neighbour spot in Config/Favors still sits on open
-- ground (docs/33 Q1). Run it after every map phase (R2-R4) and after editing Config/Favors.
-- How: Studio, EDIT mode is best (Play works too), paste the whole file into the Command Bar, press Enter, read Output.
-- It changes NOTHING: no parts, no attributes, no saves. It only raycasts and prints. Config/Favors is required from an
-- unparented copy (never put in the place) so an edit you just made to Favors.luau is what gets checked, not an old cached copy.
-- Per spot: ground within GROUND_TOLERANCE studs of the spot's Y, HEAD_ROOM studs clear above the ground, and nothing solid
-- within CLEAR_RADIUS of the spot at knee and chest height. Only collidable parts count (CanCollide off never blocks a player).
-- Owner: Dev 1 (Ace). Studio-only tool, never runs in the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GROUND_TOLERANCE = 1.2 -- the ground must be within this many studs above or below the spot's Y
local HEAD_ROOM = 6 -- clear space above the ground
local CLEAR_RADIUS = 1 -- a character is about 2 studs wide
local CHECK_HEIGHTS = { knee = 1.5, chest = 3.5 } -- studs above the ground
local TAG = "[CheckFavorAddresses]"

local Favors = require(ReplicatedStorage.Shared.Config.Favors:Clone())

-- ignore what is only there while Playing: the favor NPCs and door markers, and players' characters
local ignore = {}
for _, name in { "FavorNeighbours", "FavorHouses" } do
	local folder = workspace:FindFirstChild(name)
	if folder then
		table.insert(ignore, folder)
	end
end
for _, player in Players:GetPlayers() do
	if player.Character then
		table.insert(ignore, player.Character)
	end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = ignore
params.RespectCanCollide = true

local function hitName(result: RaycastResult): string
	return result.Instance:GetFullName()
end

-- nil when the spot is fine, otherwise the reason it fails
local function check(spot: { number }): (string?, number?)
	local x, y, z = spot[1], spot[2], spot[3]
	-- 1. ground: first solid surface from GROUND_TOLERANCE above the spot down to GROUND_TOLERANCE below it
	local down = workspace:Raycast(Vector3.new(x, y + GROUND_TOLERANCE, z), Vector3.new(0, -2 * GROUND_TOLERANCE, 0), params)
	if not down then
		return `no ground within {GROUND_TOLERANCE} studs of Y {y}`
	end
	local ground = down.Position.Y
	-- 2. head room: straight up from the ground, and back down from the top (catches a part the first ray starts inside)
	local up = workspace:Raycast(Vector3.new(x, ground + 0.05, z), Vector3.new(0, HEAD_ROOM, 0), params)
	if up then
		return `only {string.format("%.1f", up.Position.Y - ground)} studs of head room ({hitName(up)})`, ground
	end
	local fromTop = workspace:Raycast(Vector3.new(x, ground + HEAD_ROOM, z), Vector3.new(0, -(HEAD_ROOM - 0.1), 0), params)
	if fromTop then
		return `something stands on the spot, top at +{string.format("%.1f", fromTop.Position.Y - ground)} ({hitName(fromTop)})`, ground
	end
	-- 3. knee and chest: 8 rays across a circle of CLEAR_RADIUS, each from one edge through the centre to the other edge
	for label, height in CHECK_HEIGHTS do
		for k = 0, 7 do
			local angle = k * math.pi / 4
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local origin = Vector3.new(x, ground + height, z) + dir * CLEAR_RADIUS
			local hit = workspace:Raycast(origin, -dir * (2 * CLEAR_RADIUS), params)
			if hit then
				return `blocked at {label} height ({hitName(hit)})`, ground
			end
		end
	end
	return nil, ground
end

local ok, failed = 0, 0
local function report(label: string, spot: { number })
	local reason, ground = check(spot)
	local where = string.format("(%.1f, %.1f, %.1f)", spot[1], spot[2], spot[3])
	if reason then
		failed += 1
		warn(TAG, "FAIL", label, where, reason)
	else
		ok += 1
		print(TAG, "OK  ", label, where, string.format("ground Y %.2f", ground))
	end
end

for index, spot in Favors.Houses do
	report("House " .. index, spot)
end
for _, def in Favors.Neighbours do
	report("Neighbour " .. def.id, def.spot)
end
print(TAG, `done: {ok} OK, {failed} FAIL ({#Favors.Houses} houses, {#Favors.Neighbours} neighbours). Nothing was changed.`)
