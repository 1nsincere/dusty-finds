-- SafeDrop.luau (ServerScriptService.Server.Lib.SafeDrop)
-- Purpose: picks where a rider lands when they get off a jeep or tricycle: open ground at the vehicle's own level,
-- never inside a wall, a raised terrace (the Depot) or off the side of a skyway. Tries the kerb side first.
-- Owner: Dev 1 (Ace). Depends on: nothing. Used by JeepneyService and TricycleService (dropOff).

local SafeDrop = {}

local ROOT_ABOVE_FLOOR = 3 -- an R15 root sits about this high over the floor it stands on
local LEVEL_TOLERANCE = 3 -- a landing spot must be this close to the road height (stops drops off bridge edges)
local CLEAR_SIZE = Vector3.new(2.6, 4.6, 2.6) -- the space a standing character needs

-- Returns where the root should go (a Vector3), or nil if nothing nearby is safe.
-- side: studs to the right of the vehicle; back: studs behind its pivot.
function SafeDrop.find(vehicle: Model, character: Model, side: number, back: number): Vector3?
	local cf = vehicle:GetPivot()
	local ignore = { vehicle, character }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore

	-- the road the vehicle is on right now (it may be on a ramp or a skyway)
	local under = workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), params)
	local roadY = if under then under.Position.Y else cf.Position.Y - 2.5

	local right, look = cf.RightVector, cf.LookVector
	local candidates = {
		right * side - look * back, -- kerb side (the old behaviour)
		-right * side - look * back, -- the other side
		-look * (back + 7), -- behind the vehicle
		right * (side + 3) - look * back,
		-right * (side + 3) - look * back,
		look * (back + 7), -- in front
	}
	for _, offset in candidates do
		local flat = cf.Position + Vector3.new(offset.X, 0, offset.Z)
		local hit = workspace:Raycast(Vector3.new(flat.X, roadY + 6, flat.Z), Vector3.new(0, -12, 0), params)
		if hit and hit.Normal.Y > 0.7 and math.abs(hit.Position.Y - roadY) <= LEVEL_TOLERANCE then
			local body = CFrame.new(hit.Position + Vector3.new(0, CLEAR_SIZE.Y / 2 + 0.15, 0))
			local blocked = false
			for _, part in workspace:GetPartBoundsInBox(body, CLEAR_SIZE, overlap) do
				if part.CanCollide then
					blocked = true
					break
				end
			end
			if not blocked then
				return hit.Position + Vector3.new(0, ROOT_ABOVE_FLOOR, 0)
			end
		end
	end
	return nil
end

return SafeDrop
