-- Townsfolk.luau (ReplicatedStorage.Shared.Config.Townsfolk)
-- Purpose: settings and walking routes for the ambient townspeople (TownsfolkController, client only, decoration).
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by Client/Controllers/TownsfolkController.
-- Routes were generated 2026-11-24 from a walkability scan of the street level (y ~8.5): an 8-stud grid where every
-- step has ground, 6 studs of head room and a clear walk at knee and chest height, skipping shops (Workspace.Plots),
-- jeepney roads (TownT2.Transit.Roads) and canals. The first 6 start at the shops' CustomerPath.StreetEntry (Plot5, 1,
-- 4, 2, 6, 3), so people pass every shop. Each route is "x,y,z;x,y,z;..." corners only; walkers go there and back.
-- 2026-11-24 (second scan): routes 15-34 cover the upper plaza (y ~18, 8-stud grid), the sunken Warehouse square and the
-- canal walks (y ~4, 4-stud grid): shortest paths between far-apart cells, straightened into the fewest long segments that
-- have ground all the way and nothing at knee, chest or shoulder height. Re-run the scan if the town layout changes.
-- Walkers are spread over the routes in order, so phones / "Reduce effects" (CountReduced) keep the first, street routes.

local Townsfolk = {
	Count = 30, -- walkers in total (all routes), on PC (was 36, then 22 before the plaza and canal routes: Ace asked for a little fewer, 2026-11-27)
	CountReduced = 8, -- with Settings "Reduce effects" on, or on a phone / tablet
	WalkSpeed = { 4.5, 6.5 }, -- studs per second, random per walker
	PauseChance = 0.25, -- chance to stop for a moment at a corner (look around, chat)
	PauseSeconds = { 1.5, 4 },
	AnimateWithin = 160, -- studs from the camera: closer walkers animate every frame, further ones update rarely
	HideBeyond = 420, -- studs from the camera: further walkers are hidden (parented out)
	-- WP5 (docs/13): walkers follow Shared/TownGraph, a graph built from these routes (shared corners = junctions).
	GraphLegs = { 10, 400 }, -- a graph walk stops after this many legs or this many studs, then walks back
	-- Routes not used as graph edges (they keep their old there-and-back line). Dwayne's scan flagged 4, 5, 7, 9, 18, 27, 29,
	-- 30, 31; a raycast re-check in Studio on 2026-11-27 (ground within 1.2 studs every 2 studs, nothing solid at knee and
	-- chest height) passed all but route 4, which has one sample at (30,-158) where a ray hit something at y 14.4 (overhead?).
	-- Numbers are positions in Routes below.
	GraphExcluded = { 4 },
	-- Short extra walking lines that are ONLY graph edges (no walker starts on them): they reach town points (carts, benches) that no scanned
	-- route passes near. Each starts on a corner that already exists. Raycast-checked in Studio 2026-11-27 (ground within 1.2 studs every
	-- 2 studs, nothing solid at knee, chest and shoulder height). ParkBench1 in the park. (The two upper-plaza cart spurs went
	-- 2026-12-06: the new plaza ring passes every cart.)
	-- Walkers that are GUARANTEED a given route (route number = number of walkers), so a route past the Count still gets people:
	-- the entrance corridor (route 35) must have walkers, they are the ones who walk into Sulit Mart and Kainan ni Bida.
	Reserved = { [35] = 2 },
	Spurs = {
		"-218,8.5,280;-204,9.2,272",
		-- INTO the stores (WP7, raycast-checked): Sulit Mart and Kainan ni Bida off the corridor, the Sari-sari store by its door, the Panaderia from its west side
		"-80,0.8,-314;-112,0.8,-314",
		"-80,0.8,-314;-50,0.8,-314",
		"-34,8.5,-280;-34,8.5,-268;-43,8.7,-268",
		"-130,8.8,-232;-117,8.8,-234",
	},
	-- Looks: models in ReplicatedStorage.Assets.Townsfolk (any R15 model with a Humanoid). Missing folder = no walkers.

	Routes = {
		"-10,8.5,-64;-10,8.5,-48;6,8.5,-48;6,8.5,-56;-2,8.5,-56;-2,8.5,-88;-66,8.5,-88;-66,8.5,-104;-146,8.5,-104;-146,8.5,-96;-154,8.5,-96;-154,8.5,-40;-258,8.5,-40",
		-- routes 2 and 12 bent 2026-12-11 around the remap test stair (Workspace.Remap.R1_Terrace.Stair320, docs/31 R1a); raycast-checked
		"14,8.5,40;38,8.5,40;38,8.5,8;30,8.5,8;30,8.5,32;10,8.5,32;10,8.5,88;-10,8.5,88;-10,8.5,96;-26,8.5,96;-26,8.5,168;-138,8.5,168;-138,8.5,120;-130,8.5,120;-130,8.5,160",
		"-162,8.5,-184;-162,8.5,-176;-154,8.5,-176;-154,8.5,-240;-146,8.5,-240;-146,8.5,-232;-130,8.8,-232;-130,8.8,-248;-154,8.5,-248;-154,8.5,-280;-90,8.5,-280;-90,8.5,-272;-130,8.5,-272",
		"46,8.5,-96;70,8.5,-96;70,8.5,-120;30,8.5,-120;30,8.5,-200;54,8.5,-200;54,8.5,-248;62,8.5,-248;62,8.5,-256;14,8.5,-256;14,8.5,-280;-34,8.5,-280;-34,8.5,-256",
		"-130,8.5,-104;-130,8.5,-136;-66,8.5,-136;-66,8.5,-112;-82,8.5,-112;-82,8.5,-104;-122,8.5,-104;-154,8.5,-104;-154,8.5,-136;-162,8.5,-136;-162,8.5,-120;-250,8.5,-120;-250,8.5,-128;-170,8.5,-128;-170,8.5,-136;-178,8.9,-136",
		"30,8.5,160;54,8.5,160;54,8.5,144;6,8.5,144;6,8.5,168;-74,8.5,168;-74,8.5,184;-138,8.5,184;-138,8.5,120;-130,8.5,120;-130,8.5,168;-82,8.5,168;-82,8.5,176",
		"-122,8.5,296;-250,8.5,296;-250,8.5,288;-218,8.5,288;-218,8.5,280;-234,8.5,280;-234,8.5,192;-250,8.5,192;-250,8.5,144;-242,8.5,144;-242,8.5,112;-250,8.5,112;-250,8.5,136",
		"6,8.5,-16;6,8.5,-40;-2,8.5,-40;-2,8.5,-88;-66,8.5,-88;-66,8.5,-104;-90,8.5,-104;-90,8.5,-112;-154,8.5,-112;-154,8.5,-136;-66,8.5,-136;-66,8.5,-112;-82,8.5,-112;-82,8.5,-128;-130,8.5,-128;-130,8.5,-120;-90,8.5,-120",
		"-250,8.5,-48;-250,8.5,-40;-154,8.5,-40;-154,8.5,-112;-146,8.5,-112;-146,8.5,-128;-154,8.5,-128;-154,8.5,-136;-82,8.5,-136;-82,8.5,-104;-66,8.5,-104;-66,8.5,-88;-2,8.5,-88;-2,8.5,-80;-58,8.5,-80",
		"-218,8.5,40;-218,8.5,32;-210,8.5,32;-210,8.5,16;-162,8.5,16;-162,8.5,80;-250,8.5,80;-250,8.5,192;-202,8.5,192;-202,8.5,200;-210,8.5,200;-210,8.5,224;-178,8.5,224;-178,8.5,296;-250,8.5,296;-250,8.5,288;-226,8.5,288",
		-- the two routes above/below bent 2026-12-11 around remap stair Stair120 (docs/31 R1b); raycast-checked
		"-130,8.5,-144;-66,8.5,-144;-66,8.5,-136;-138,8.5,-136;-138,8.5,-104;-154,8.5,-104;-154,8.5,-40;-162,8.5,-40;-162,8.5,-16;-186,8.5,-16;-186,8.5,-24;-170,8.5,-24",
		"38,8.5,88;38,8.5,112;-26,8.5,112;-26,8.5,88;14,8.5,88;14,8.5,64;38,8.5,64;38,8.5,80;20,8.5,80;20,8.5,104;30,8.5,104",
		"94,8.5,-280;-34,8.5,-280;-34,8.5,-256",
		"-178,8.5,200;-210,8.5,200;-210,8.5,224;-234,8.5,224;-234,8.5,192;-250,8.5,192;-250,8.5,80;-106,8.5,80",
		-- 2026-11-27: routes 17 and 18 had a leg straight THROUGH the Fishball and Pandesal carts; each now detours round the cart (raycast-checked).
		-- upper plaza (y ~18). 2026-12-06 (Sean): ONE ring path round the water, r = 56 from the fountain (-80, 0), in four
		-- quarters that share their end corners; it dips to r = 52.5 in front of the kids park (a = 118..152) and passes 10 studs
		-- in front of every food cart and market stall (Workspace.PlazaRefresh). Raycast-checked in Studio the same day
		-- (ground every stud, nothing solid in a 1.6 x 4 box). The old lines ran through the new stalls and the park.
		"-80.0,18.2,-56.0;-65.5,18.2,-54.1;-52.0,18.2,-48.5;-40.4,18.2,-39.6;-31.5,18.2,-28.0;-25.9,18.2,-14.5;-24.0,18.2,0.0",
		"-24.0,18.2,0.0;-25.9,18.2,14.5;-31.5,18.2,28.0;-40.4,18.2,39.6;-52.0,18.2,48.5;-65.5,18.2,54.1;-80.0,18.2,56.0",
		"-136.0,18.2,0.0;-134.1,18.2,-14.5;-128.5,18.2,-28.0;-119.6,18.2,-39.6;-108.0,18.2,-48.5;-94.5,18.2,-54.1;-80.0,18.2,-56.0",
		"-80.0,18.2,56.0;-94.5,18.2,54.1;-100.6,18.2,51.0;-104.6,18.2,46.4;-110.9,18.2,42.5;-117.1,18.2,37.1;-122.5,18.2,30.9;-126.4,18.2,24.6;-131.0,18.2,20.6;-134.1,18.2,14.5;-136.0,18.2,0.0",
		-- Warehouse square (sunken, y ~4)
		"-108,4.0,296;-28,4.0,280",
		"8,4.1,192;0,4.0,228",
		"-108,4.1,192;8,4.0,228",
		-- canal walks (y ~4)
		"-264,4.0,288;-260,4.8,112",
		"-144,4.8,-148;-204,4.0,-136;-256,4.0,-136;-264,4.0,-132;-264,4.0,-44",
		"-264,4.0,-32;-260,4.0,92",
		"-264,4.0,-212;-260,4.0,-320",
		"-280,4.0,288;-280,4.0,108",
		"16,4.0,-224;8,4.0,-236;12,4.0,-252;4,4.0,-264;-16,4.0,-268;-28,4.0,-260;-32,4.0,-240;-48,4.0,-232;-52,4.0,-232",
		"-280,4.0,-44;-280,4.0,-196",
		"28,4.0,-76;24,4.0,-128;28,4.0,-164",
		"-156,4.0,-172;-188,4.0,-164;-256,4.0,-160",
		"32,4.0,-8;60,4.0,12;112,4.0,24",
		"4,4.4,-184;-4,4.0,-216;-8,4.0,-220;-16,4.0,-220;-52,4.0,-200;-56,4.4,-200",
		"8,4.8,-68;4,4.0,-112;4,4.0,-164;8,4.4,-164",
		"-108,4.4,300;8,4.4,300",
		-- entrance corridor between Sulit Mart and Kainan ni Bida (entrance level, y 0.8): a walker route so people walk in and out of both (2026-11-27)
		"-80,0.8,-286;-80,0.8,-314;-80,0.8,-330",
	},
}

return Townsfolk
