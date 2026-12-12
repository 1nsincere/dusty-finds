-- Favors.luau (ReplicatedStorage.Shared.Config.Favors)
-- Purpose: neighbour side quests (docs/23 step 3). Add a neighbour here to add a favor.
-- Owner: Dev 1 (Ace) / Dev 3 (Sean). Depends on: category and rarity names from Config/Items.

local Favors = {
	Enabled = true,
	ShowNeighbours = false, -- 2026-12-12 (Sean): the neighbours don't stand around town for now; requests are taken at the boards
	PerDay = 3,
	PayMultiplier = 1.3, -- x the item's shelf price: walking there is worth it
	FarStuds = 220, -- a house this far from the neighbour counts as a long delivery
	FarPayMultiplier = 1.6, -- long deliveries pay more (and are where a ride pass is worth having)
	Xp = 15,
	Reach = 12,
	BoardReach = 18, -- studs from a favor board where a request can be accepted (the window closes past this too)

	-- delivery addresses: the ground in front of real house doors around town. One is picked at random for each favor.
	-- 2026-12-12 (docs/33 Q1, after the R8/R9/R11 remap): 4, 5, 9 and 13 moved to the nearest standing house door
	-- (their houses were archived: seawall road, depot road, house thinning). Same numbers, so saved favors stay valid.
	Houses = {
		{ 118, 8.5, 113.9 }, { 38.9, 8.5, 225.5 }, { 150, 8.5, 252.9 }, { 92, 8.55, 258.3 }, { -185.5, 8.55, 45.3 },
		{ -173, 8.5, -36.9 }, { -201, 8.5, 17.1 }, { 26.1, 8.5, -214.5 }, { -141.5, 8.5, 261.3 }, { -174.9, 8.5, 265 },
		{ -249.5, 8.5, 57.1 }, { -244, 8.5, -36.9 }, { -111.7, 8.5, 249 },
		-- 14, 15 (2026-12-11, docs/33 Q1): DistrictD infill doors 77 and 88 studs from Ma'am Cora, so her first favor of
		-- the day is a short walk (every other address is under 60 or over FarStuds from her). Added at the END: saves
		-- store a house by its number, so never insert above this line.
		{ 38, 8.5, -252.8 }, { 129.8, 8.5, -221.5 },
		-- 16-18 (2026-12-12, docs/33 Q1/Q3): the north row (InfillHouse door, Z -363, ground Y 0.4; the jeep lane is 6 studs
		-- off, Reach 12 lets you hand over from the kerb) and two DistrictF doors by the fishing board. Raycast-checked:
		-- ground under the spot, 5+ studs head room, nothing solid at body height.
		{ 73, 0.4, -360.2 }, { -226, 8.55, -181.8 }, { -234.2, 8.55, -205 },
	},

	-- favor boards (docs/33 Q2): Studio parts tagged "FavorBoard" with a string attribute District (one of these keys).
	-- A board lists every neighbour, the ones from its own district first. Its prompt opens the request window.
	DistrictNames = {
		Plaza = "Fiesta Plaza", Gardens = "West Gardens", Salvage = "South Salvage Yard",
		City = "City Side", Fishing = "North Fishing Village", East = "East Side",
	},

	-- spot = the ground in front of a real house door; face = the direction they look;
	-- district = which favor board lists them first (a key of DistrictNames)
	Neighbours = {
		{ id = "AteJoy", name = "Ate Joy", district = "Plaza", model = "Teen", spot = { 118, 8.5, 114.3 }, face = { 0, 0, 1 },
			want = "something for the kitchen (2★ or better)", category = "Kitchen", minStars = 2,
			ask = "Sira na ang gamit ko sa panaderia. May maayos ka ba?", thanks = "Salamat! Libre pandesal ka bukas." },
		{ id = "Bunso", name = "Bunso", district = "Salvage", model = "Kid", spot = { 39.3, 8.5, 225.5 }, face = { 1, 0, 0 },
			want = "a toy (any condition you restored)", category = "Toys", minStars = 1,
			ask = "Pwede po ba akong magkaroon ng laruan?", thanks = "Yehey! Thank you po!" },
		{ id = "LolaNena", name = "Lola Nena", district = "Gardens", model = "Grandpa", spot = { -173.5, 8.55, 56.7 }, face = { 0, 0, -1 },
			want = "something old for the home (Decor, 2★ or better)", category = "Decor", minStars = 2,
			ask = "Apo, hanap ko yung pampaganda ng sala, gaya noong araw.", thanks = "Ay, naalala ko tuloy ang lolo mo." },
		{ id = "MaamCora", name = "Ma'am Cora", district = "City", model = "Collector", spot = { 53, 8.5, -174.7 }, face = { 0, 0, 1 },
			want = "a Rare or better piece (2★ or better)", rarities = { "Rare", "Epic", "Legendary", "Relic", "Mythic", "Secret" }, minStars = 2,
			ask = "I'm looking for something special for my collection.", thanks = "Exquisite. You have a good eye." },
		-- Q3 (2026-12-12): the two categories nobody asked for yet. Models are copies of the Jogger / Vendor looks in ServerStorage.NPCs.
		{ id = "KuyaBert", name = "Kuya Bert", district = "Fishing", model = "KuyaBert", spot = { -207, 8.55, -181.8 }, face = { 0, 0, -1 },
			want = "a music thing (any condition you restored)", category = "Music", minStars = 1,
			ask = "Pre, sira na gitara ko. Wala na tuloy harana sa pier mamayang gabi. May maayos ka?",
			thanks = "Solid! Libre kanta ka mamaya, pre. Request mo lang." },
		{ id = "TitoJun", name = "Tito Jun", district = "East", model = "TitoJun", spot = { 169, 0.4, -360.2 }, face = { 0, 0, 1 },
			want = "something electronic (2★ or better)", category = "Electronics", minStars = 2,
			ask = "Hijo, ang dami kong customer pero kulang piyesa. May lumang radyo ka ba diyan na gumagana pa?",
			thanks = "Ayos 'to ah! Pag may sira ka, dito ka na, discount ka sa'kin." },
	},
}

return Favors
