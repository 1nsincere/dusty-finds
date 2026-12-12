-- Gears.luau (ReplicatedStorage.Shared.Config.Gears)
-- Purpose: gears that are NOT ride passes (those come from Config.Monetization kind "Ride"): what each gear is, who gets it and
-- how it behaves. GearService (server) puts them in the Backpack; each gear's own client controller does the feel.
-- Owner: Dev 3 (Sean) for the feel, Dev 1 (Ace) for who gets it. Depends on: nothing.
-- Used by: GearService (server), PayongController + PhoneCameraController (client), Tests/GearCheck.
--
-- giveTo: "Everyone" = every player gets it on each spawn; "Pass" = players who own the game pass `pass` (a Config.Monetization
-- id of kind "Gear"; ownership is saved in data.entitlements like every pass); "DevTools" = only through DevTools `gear` (for
-- testing a gear before Ace decides how players earn it). The gear itself is never saved: it is given again on each spawn.

local Gears = {}

Gears.ORDER = { "Payong", "Camera" } -- hotbar order after the ride gears

Gears.BY_ID = {
	-- Payong (umbrella), 2026-12-12: equip it, jump off a bridge or anything high, and it opens like a small paraglider:
	-- you fall slowly and glide forward, steering with the movement keys / thumbstick. A placeholder model built from Parts.
	Payong = {
		id = "Payong",
		name = "Payong",
		toolTip = "Jump from up high and glide down",
		giveTo = "Pass", -- a 29 R$ game pass (user, 2026-12-12: replaces "free for everyone", docs/36 Camera + Payong)
		pass = "PayongPass",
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

	-- Selfie Camera (phone), 2026-12-12, a 49 R$ pass: hold it and your view becomes a phone camera that follows you live.
	-- Selfie = the camera in front of you, facing you (it follows your face through walking, jumps and emotes); Rear = in
	-- front of you looking where you look, like a phone's back camera. Flip and Snap buttons on screen (keys V and C). Works with
	-- Roblox's own camera face tracking (your avatar copies your face) when a player turns it on; nothing here needs it.
	-- PhoneCameraController (client) does all of it; the server only gives the phone. A placeholder phone built from Parts.
	Camera = {
		id = "Camera",
		name = "Selfie Camera",
		toolTip = "Selfie or rear view, then snap!",
		giveTo = "Pass",
		pass = "CameraPass",
		camera = {
			startMode = "Selfie", -- "Selfie" or "Rear": the view when you take the phone out
			selfieDistance = 5.5, -- studs in front of your head (an arm-and-a-bit: face, shoulders and emotes in view)
			selfieHeight = 0.9, -- studs above your head: a slightly high selfie angle
			selfieAim = -0.4, -- the camera looks this far below the head's centre, so your shoulders show too
			mirrorSelfie = true, -- in selfie, left / right follow the screen (D walks right on screen), like a phone's preview (user 2026-12-12)
			rearForward = 1.6, -- studs in front of your head for the back camera (where the phone is)
			rearHeight = 0.2,
			follow = 12, -- how tightly the camera follows you (higher = tighter, lower = smoother and floatier)
			wallGap = 0.4, -- stops this far in front of a solid wall between you and the camera
			minZoom = 8, -- while held, the normal camera can't zoom into first person (that would hide your avatar)
			snapCooldown = 0.6, -- seconds between snaps
			buttonsLift = 100, -- the Flip / Snap buttons sit this many pixels above the bottom (clear of the hotbar)
		},
		model = {
			body = Color3.fromRGB(40, 44, 52), -- dark phone
			case = Color3.fromRGB(255, 138, 61), -- orange case edge
			screen = Color3.fromRGB(120, 200, 255),
			lens = Color3.fromRGB(12, 12, 14),
			-- how the hand holds it (Tool.Grip): upright, held a little below the middle. Placeholder: if the phone sits at a
			-- wrong angle in Play, turn it here, e.g. CFrame.new(0, -0.3, 0) * CFrame.Angles(0, math.rad(180), 0) to face it round
			grip = CFrame.new(0, -0.3, 0),
		},
	},
}

return Gears
