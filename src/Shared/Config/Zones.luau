-- Zones.luau (ReplicatedStorage.Shared.Config.Zones)
-- Purpose: special places with their own mood. Walking into one blends in its own lighting (LightingController) and
-- switches the music to its own playlist (SoundController, Sounds.MUSIC[music]); walking out blends back.
-- Owner: Dev 1 (Ace). Depends on: nothing. Used by: Client LightingController, Client SoundController.
-- Data only: boxes are world-space and axis-aligned (min/max corners). Colours are { r, g, b } 0-255.

local Zones = {}

-- ShinShin's House (Workspace.TownT2.Phase7.DistrictG.GFHouse): the whole fenced lot, garden included. Dreamy pink
-- golden hour: a little darker (so the lamps and LED strips read indoors), rosy tint and haze, softer bloom.
Zones.ShinShin = {
	min = Vector3.new(212, -10, -399),
	max = Vector3.new(330, 90, -284),
	priority = 1,
	music = "shinshin",
	blendSpeed = 0.06, -- per look update (10 Hz): ~2 s to fully blend in or out
	look = {
		brightness = 2.1,
		exposure = -0.2,
		ambient = { 120, 96, 120 },
		outdoor = { 150, 120, 140 },
		ccTint = { 255, 226, 240 },
		tintAmount = 1,
		ccSat = 0.12,
		ccContrast = 0.08,
		bloom = 0.35,
		atmoColor = { 255, 206, 230 },
		atmoDensity = 0.34,
		atmoHaze = 1.8,
	},
}

-- Inside ShinShin's House (the walls, both floors, the tower): its own calm, warm interior tone that stays the same day
-- and night, so the chandeliers, lamps and LED strips carry the mood. Wins over the garden zone (higher priority).
-- Numbers tuned by eye in Studio (2026-12-04). ccSat / ccContrast / bloom ADD to the day/night values (negative = less).
Zones.ShinShinInside = {
	min = Vector3.new(267.5, 3.5, -396),
	max = Vector3.new(324.5, 42, -285.5),
	priority = 2,
	music = "shinshin",
	blendSpeed = 0.08,
	look = {
		brightness = 1.6,
		exposure = -0.45,
		ambient = { 96, 82, 90 },
		outdoor = { 120, 100, 115 },
		ccTint = { 255, 232, 228 },
		tintAmount = 1,
		ccSat = -0.08,
		ccContrast = -0.02,
		bloom = -0.15,
		atmoColor = { 255, 214, 232 },
		atmoDensity = 0.3,
		atmoHaze = 1.2,
	},
}

function Zones.contains(zone, position: Vector3): boolean
	local lo, hi = zone.min, zone.max
	return position.X >= lo.X and position.X <= hi.X and position.Y >= lo.Y and position.Y <= hi.Y
		and position.Z >= lo.Z and position.Z <= hi.Z
end

-- The zone the given position is in (the highest priority one when zones overlap), or nil.
function Zones.at(position: Vector3)
	local best, bestName = nil, nil
	for name, zone in Zones do
		if type(zone) == "table" and zone.min and Zones.contains(zone, position) then
			if best == nil or (zone.priority or 1) > (best.priority or 1) then
				best, bestName = zone, name
			end
		end
	end
	return best, bestName
end

return Zones
