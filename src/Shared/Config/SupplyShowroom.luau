-- SupplyShowroom.luau (ReplicatedStorage.Shared.Config.SupplyShowroom)
-- Purpose: settings of the live crate display behind the Supply Crates counter in the Warehouse (SupplyShowroomController,
-- client only). It shows every crate in Config/Crates as its real box model on a stepped display, cheapest at the front,
-- with a plaque: price and level, locked for your level, or Coming soon. Data only. The crates themselves stay in
-- Config/Crates (Ace); a new crate there gets a spot here by itself.
-- Owner: Dev 3 (Sean), 2026-12-05. Depends on: nothing.

return {
	Enabled = true,
	Scale = 1.5, -- the box models are only 2-3.5 studs; 1.5x reads from the counter
	-- Centre of the display's footprint on the stall floor (floor top y = 5). The six crate pallets that stood here were removed
	-- from the Warehouse generator and its meshes on 2026-12-05 (Ace's OK). Stall floor: x -29.5..7.5 (wall shelves from x ~5.7).
	Center = Vector3.new(-11, 5, 273.5), -- x = the Supply Crates stall's centre line (its counter and sign; moved from -17.5 on 2026-12-05)
	Width = 21,
	TierDepth = 6,
	TierHeights = { 1, 3.5, 6 }, -- front to back; each step is high enough that its crates show over the row in front
	PerRow = 4, -- 11 crates -> rows of 4 / 4 / 3
	SwayDegrees = 20, -- crates turn gently to and fro, facing the hall
	SwaySeconds = 10,
	-- riser glow by Config/Crates tier; crates marked comingSoon glow violet
	TierColors = {
		[1] = Color3.fromRGB(95, 209, 107),
		[2] = Color3.fromRGB(77, 163, 255),
		[3] = Color3.fromRGB(255, 200, 58),
	},
	ComingSoonColor = Color3.fromRGB(176, 112, 255),
	LockedColor = Color3.fromRGB(255, 110, 96),
}
