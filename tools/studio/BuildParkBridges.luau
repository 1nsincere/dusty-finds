--!nocheck
-- BuildParkBridges.luau: run in the Studio Command Bar (Edit mode), or paste via MCP execute_luau. Re-runnable.
-- Swaps the 4 flat limestone bridges over the Bayan park moat for copies of the canal bridges (CanalTownWow.BridgesArt.Bridge7:
-- stone humpback arch, iron rail, lamps, leaves + flowers), so the park matches the rest of the canal town (2026-12-08).
--   * art:  Workspace.CanalTownWow.BayanPark.Bridges.ParkBridge1..4 (no collisions, like the canal bridge art)
--   * walk: Workspace.CanalTownWow.Park.BridgeWalk: invisible planks shaped like the arch + side walls (players walk on
--           these; ParkLifeController's ground raycast also uses the Park folder, so NPCs follow the hump)
--   * the old BridgeDeck / BridgeRampA / BridgeRampB / Parapet parts are MOVED to ServerStorage.ParkBridgesBackup_20261208.
-- Arch profile measured on Bridge7 (height above its ends): 0 at +-14.4, 2.3 at +-10.5, 4.5 flat for |x| < 7.

local town = workspace.CanalTownWow
local park, art = town.Park, town.BayanPark
local SOURCE = town.BridgesArt.Bridge7
local CENTRE = Vector3.new(-80, 0, 0)
local LANDING = 18.2 -- between the island (18.35) and the lawn (18.05)
local PROFILE = { { -14.4, 0 }, { -10.5, 2.3 }, { -7, 4.5 }, { 7, 4.5 }, { 10.5, 2.3 }, { 14.4, 0 } }
local WIDTH, WALL_H = 8.4, 3.2

-- 1. where the bridges are: the old decks (or, after a first run, the backup)
local backup = game.ServerStorage:FindFirstChild("ParkBridgesBackup_20261208")
if backup == nil then
	backup = Instance.new("Folder")
	backup.Name = "ParkBridgesBackup_20261208"
	backup.Parent = game.ServerStorage
end
for _, p in park:GetChildren() do
	if p.Name == "BridgeDeck" or p.Name == "BridgeRampA" or p.Name == "BridgeRampB" or p.Name == "Parapet" then
		p.Parent = backup
	end
end
local centres = {}
for _, p in backup:GetChildren() do
	if p.Name == "BridgeDeck" then
		table.insert(centres, Vector3.new(p.Position.X, 0, p.Position.Z))
	end
end
assert(#centres == 4, "expected 4 old bridge decks, found " .. #centres)

-- 2. art
local old = art:FindFirstChild("Bridges")
if old then
	old:Destroy()
end
local bridges = Instance.new("Folder")
bridges.Name = "Bridges"
local oldWalk = park:FindFirstChild("BridgeWalk")
if oldWalk then
	oldWalk:Destroy()
end
local walk = Instance.new("Folder")
walk.Name = "BridgeWalk"

local function plank(name: string, a: Vector3, b: Vector3, side: number?)
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b, Vector3.yAxis)
	local len = (b - a).Magnitude + 0.3
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch = true, true, false
	p.Transparency = 1
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	if side then
		p.Size = Vector3.new(0.6, WALL_H, len)
		p.CFrame = cf * CFrame.new(side * (WIDTH / 2 + 0.3), WALL_H / 2, 0)
		p.CanQuery = false -- never a "ground" for the NPC raycast
	else
		p.Size = Vector3.new(WIDTH, 1, len)
		p.CFrame = cf * CFrame.new(0, -0.5, 0)
		p.CanQuery = true
	end
	p.Parent = walk
	return p
end

for i, c in centres do
	local dir = Vector3.new(c.X - CENTRE.X, 0, c.Z - CENTRE.Z).Unit
	local base = Vector3.new(c.X, LANDING, c.Z)
	local model = SOURCE:Clone()
	model.Name = "ParkBridge" .. i
	model:PivotTo(CFrame.fromMatrix(base, dir, Vector3.yAxis))
	model.Parent = bridges
	for k = 1, #PROFILE - 1 do
		local a = base + dir * PROFILE[k][1] + Vector3.new(0, PROFILE[k][2], 0)
		local b = base + dir * PROFILE[k + 1][1] + Vector3.new(0, PROFILE[k + 1][2], 0)
		plank("Walk", a, b)
		plank("Wall", a, b, -1)
		plank("Wall", a, b, 1)
	end
end
bridges.Parent = art
walk.Parent = park
game:GetService("ChangeHistoryService"):SetWaypoint("Canal-style park bridges")
print(`[BuildParkBridges] {#centres} bridges, {#walk:GetChildren()} walk parts, old parts in ServerStorage.{backup.Name}`)
return `{#centres} bridges, {#walk:GetChildren()} walk parts`
