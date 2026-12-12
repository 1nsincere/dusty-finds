-- Gears.luau (ReplicatedStorage.Shared.Config.Gears)
-- Purpose: gears that are NOT ride passes (those come from Config.Monetization kind "Ride"): what each gear is, who gets it and
-- how it behaves. GearService (server) puts them in the Backpack; each gear's own client controller does the feel.
-- Owner: Dev 3 (Sean) for the feel, Dev 1 (Ace) for who gets it. Depends on: nothing.
-- Used by: GearService (server), PayongController (client), Tests/GearCheck.
--
-- giveTo: "Everyone" = every player gets it on each spawn; "DevTools" = only through DevTools `gear` (for testing a gear before
-- Ace decides how players earn it). Nothing here is saved: a gear given to everyone needs no player data.

local Gears = {}

Gears.ORDER = { "Payong" } -- hotbar order after the ride gears

Gears.BY_ID = {
	-- Payong (umbrella), 2026-12-12: equip it, jump off a bridge or anything high, and it opens like a small paraglider:
	-- you fall slowly and glide forward, steering with the movement keys / thumbstick. A placeholder model built from Parts.
	Payong = {
		id = "Payong",
		name = "Payong",
		toolTip = "Jump from up high and glide down",
		giveTo = "Everyone", -- NEEDS ACE: free for all, a level reward, or a pass? (docs/36 2026-12-12)
		glide = {
			fallSpeed = 7, -- studs/s straight down while gliding (normal falling reaches 50+)
			glideSpeed = 22, -- studs/s forward; under Sprint (26) so MovementTelemetry never counts it as too fast
			idleForward = 0.6, -- with no movement input you still drift forward at this share of glideSpeed (like a paraglider)
			turnRate = 4, -- how quickly the glide turns to a new direction (higher = snappier)
			openAfter = 0.2, -- seconds of falling before it opens, so an ordinary jump on flat ground stays normal
			openFallSpeed = 8, -- ...and only once you fall faster than this (studs/s), so it opens on the way down
		},
		model = {
			canopy = Color3.fromRGB(214, 58, 64), -- red, with a gold rim
			rim = Color3.fromRGB(240, 192, 66),
			shaft = Color3.fromRGB(70, 56, 48),
			handle = Color3.fromRGB(150, 104, 62),
		},
	},
}

return Gears
