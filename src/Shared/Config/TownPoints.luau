-- TownPoints.luau (ReplicatedStorage.Shared.Config.TownPoints)
-- Purpose: named places townsfolk stop at (WP5 step B, docs/13): food carts on the upper plaza, park benches. A walker that
-- passes within `Reach` studs of a point on a graph edge may stop on that edge, face the point and wait (and say a line).
-- Owner: Dev 2 (Dwayne) / Dev 3 (Sean). Depends on: nothing. Read by TownsfolkController via Shared.TownGraph.stopsFor.
-- `pos` is the thing the walker looks at (cart / bench), read from the Studio map 2026-11-27. Add a point = add a row. Stops
-- are cosmetic only: no money, no economy. WP6 reuses the vendor rows (kind = "vendor") for the cart loops.

local TownPoints = {
	Reach = 14, -- studs: the closest scanned walking line must pass this near the point, else the point is unused
	Chance = 0.6, -- chance a walker stops when it passes a point
	Points = {
		-- upper plaza food carts (y 18): Workspace.CanalTownAssembly.FoodCarts.<Name>Cart. 2026-12-08: Blender carts in a new layout
		-- (tools/studio/BuildFoodCarts.luau): a hawker nook of three in the south-east, pandesal by the museum path, halo-halo west, taho north.
		{ id = "BananaCue", kind = "vendor", pos = Vector3.new(-36.2, 18, 43.8), dwell = { 3, 6 } },
		{ id = "Barbecue", kind = "vendor", pos = Vector3.new(-24.0, 18, 31.0), dwell = { 3, 6 } },
		{ id = "Taho", kind = "vendor", pos = Vector3.new(-66.3, 18, -59.4), dwell = { 3, 6 } },
		{ id = "HaloHalo", kind = "vendor", pos = Vector3.new(-142.1, 18, 15.5), dwell = { 3, 6 } },
		{ id = "Fishball", kind = "vendor", pos = Vector3.new(-49.5, 18, 55.1), dwell = { 3, 6 } },
		{ id = "Pandesal", kind = "vendor", pos = Vector3.new(-68.4, 18, 59.9), dwell = { 3, 6 } },
		-- the plaza market (2026-12-06, Sean): Workspace.PlazaRefresh.Market.Stall_<id>; the shopkeeper stands behind the counter
		{ id = "StallBulaklak", kind = "vendor", pos = Vector3.new(-135.0, 18.4, -37.1), vendorPos = Vector3.new(-137.3, 18.65, -38.6), dwell = { 3, 6 } },
		{ id = "StallPrutas", kind = "vendor", pos = Vector3.new(-127.0, 18.4, -47.0), vendorPos = Vector3.new(-128.9, 18.65, -48.9), dwell = { 3, 6 } },
		{ id = "StallGulay", kind = "vendor", pos = Vector3.new(-117.1, 18.4, -55.0), vendorPos = Vector3.new(-118.6, 18.65, -57.3), dwell = { 3, 6 } },
		{ id = "StallKakanin", kind = "vendor", pos = Vector3.new(-42.9, 18.4, -55.0), vendorPos = Vector3.new(-41.4, 18.65, -57.3), dwell = { 3, 6 } },
		{ id = "StallAntigo", kind = "vendor", pos = Vector3.new(-33.0, 18.4, -47.0), vendorPos = Vector3.new(-31.1, 18.65, -48.9), dwell = { 3, 6 } },
		{ id = "StallLaruan", kind = "vendor", pos = Vector3.new(-25.0, 18.4, -37.1), vendorPos = Vector3.new(-22.7, 18.65, -38.6), dwell = { 3, 6 } },
		-- WP7 (light version): town STORES with a shopkeeper inside, walkers stop out front as customers. `vendorPos` = where the
		-- shopkeeper stands (inside, behind the window / door), because a store front is not a cart you can walk around.
		-- Workspace.CanalTownWow.BlenderBuildings.SariSari (open grilled front facing +X) and .Bakery ("Panaderia", door facing +Z).
		{ id = "SariSari", kind = "vendor", pos = Vector3.new(-47, 8.7, -268), vendorPos = Vector3.new(-52, 8.7, -268), dwell = { 3, 6 } },
		{ id = "Panaderia", kind = "vendor", pos = Vector3.new(-117, 8.7, -240), vendorPos = Vector3.new(-117, 8.7, -242), dwell = { 3, 6 } },
		-- the two malls on the entrance corridor (open fronts, entrance level y 0.8): the shopkeeper stands at the back, customers walk in
		{ id = "SulitMart", kind = "vendor", pos = Vector3.new(-120, 0.8, -314), vendorPos = Vector3.new(-124, 0.8, -314), dwell = { 3, 6 } },
		{ id = "KainanNiBida", kind = "vendor", pos = Vector3.new(-42, 0.8, -314), vendorPos = Vector3.new(-38, 0.8, -314), dwell = { 3, 6 } },
		-- park benches: Workspace.Environment.Districts.Park.BenchSeat
		{ id = "ParkBench1", kind = "bench", pos = Vector3.new(-200, 11, 270), dwell = { 5, 10 } },
		{ id = "ParkBench2", kind = "bench", pos = Vector3.new(-207, 11, 232), dwell = { 5, 10 } },
	},
	-- Short bubble lines per kind (subtle Filipino flavour, kid friendly). Shown only to close, animating walkers.
	Lines = {
		vendor = { "Isang order po!", "Ang bango naman!", "Kuya, isa nga!", "Magkano po?" },
		bench = { "Pahinga muna.", "Ang ganda ng hangin.", "Ang sarap umupo." },
		-- what the VENDOR says (WP6): calling out to the plaza, and while a walker is stopped at the cart
		vendorCall = { "Mainit pa po!", "Tara, bili na!", "Sariwa po dito!", "Dito na po kayo!" },
		vendorServe = { "Heto na po!", "Salamat po!", "Eto po ang sukli!" },
	},
	CustomerClearance = 3.5, -- studs: a walker waiting at a point stands at least this far from it (a walking line can run right through a cart)
	VendorStandOff = 2.5, -- studs: the vendor stands this far past the cart's centre, on the side away from the customer
	VendorCallEvery = 18, -- seconds between a vendor's calls (each vendor has its own phase)
	VendorCallFor = 3, -- seconds a call stays up
	VendorServeFor = 2.5, -- seconds the "Heto na po!" line stays up after a customer arrives
}

return TownPoints
