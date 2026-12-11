-- Messes.luau (ReplicatedStorage.Shared.Config.Messes)
-- Purpose: shop messes and the Spotless bonus (docs/23 step 1). All tuning lives here.
-- Owner: Dev 1 (Ace). Depends on: nothing.

local Messes = {
	Enabled = true,
	MinLevel = 3, -- brand new players learn the core loop first
	MaxActive = 2, -- per shop
	CooldownSeconds = 180, -- at least this long between two new messes
	ChancePerCustomer = 0.35, -- rolled when a customer leaves
	Swings = 3, -- sweeps needed to clear one
	Reach = 10, -- studs
	SweepXp = 2,

	-- No mess left longer than GraceSeconds for AfterSeconds = a higher tip chance
	Spotless = { AfterSeconds = 600, GraceSeconds = 60, TipBonus = 0.10 },

	-- which mess each customer type leaves
	ByCustomer = { Kid = "Mud" },
	Default = "Dust",
	Types = {
		Dust = { name = "Dust pile", color = { 158, 140, 112 } },
		Mud = { name = "Muddy footprints", color = { 96, 66, 42 } },
	},
}

return Messes
