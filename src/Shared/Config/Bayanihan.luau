-- Bayanihan.luau (ReplicatedStorage.Shared.Config.Bayanihan)
-- Purpose: the numbers for the carolers at your door and the Bayanihan Drive (docs/21 sections 3.3 + 3.4). DATA only.
-- Owner: Dev 1 (Ace): tune freely. Read by DoorVisitorService + BayanihanService (server), BayanihanCheck (tests).
-- Rules (docs/21 section 1): a SINK, never a source. Giving is optional and small, saying no costs nothing, and every reward is
-- cosmetic or tiny. No Robux anywhere.

return {
	-- ===== carolers (DoorVisitorService) =====
	Visitor = "Carolers", -- the Pasko door visitor; a later season swaps this (Bagong Taon: torotot kids)
	Season = "Pasko", -- only while Config.Seasons says this season is on
	VisitHours = { 14, 19 }, -- game hours: late afternoon, while the shop is open
	OwnerRange = 90, -- studs: the owner must be this close to their shop door for the carolers to come
	StayFor = 75, -- seconds they sing before they say goodbye on their own
	ThanksFor = 8, -- seconds of the thank-you song after the owner answers
	VisitGap = 25, -- seconds between one visit ending and the next one starting (anywhere in the server)
	CheckEvery = 6, -- seconds between checks for a shop to visit
	SingEvery = 4.5, -- seconds between sung lines
	Kids = { "Bunso", "Totoy" }, -- cast kids (Config.Cast); one extra kid joins them

	-- the pamasko gift: cash = base x mult, base = BaseCash + level x PerLevel. Small on purpose.
	BaseCash = 20,
	PerLevel = 10,
	Tiers = {
		{ id = "Small", mult = 1, points = 1, label = "Give a little" },
		{ id = "Big", mult = 3, points = 4, label = "Give pamasko" },
	},
	-- items: only DIRTY Common / Uncommon finds (a good find can never be given away by mistake); the cheapest one goes
	ItemRarities = { Common = 3, Uncommon = 6 }, -- rarity -> Bayanihan points

	-- ===== the Bayanihan Drive (BayanihanService) =====
	SeasonKey = "Pasko2026", -- points belong to this season; change it next year and everyone starts again at 0
	DailyPointCap = 30, -- per player per real (UTC) day: stops farming cheap crates into points
	GoalPoints = 40, -- server-wide gift pile goal; each Noche Buena raises the next goal
	GoalGrowth = 1.5,
	StageAt = { 0, 1 / 3, 2 / 3 }, -- gift pile stage 1 / 2 / 3 shows from this share of the goal
	NocheBuenaXp = 50, -- everyone online when the pile fills (small, the moment is the reward)
	NocheBuenaSeconds = 60, -- Workspace attribute NocheBuena stays on this long (park + client effects read it)
	-- personal milestones (season points): placeholder cosmetic rewards until the Blender art exists (docs/21 decision 4)
	Milestones = {
		{ points = 5, id = "Salamat", label = "Salamat card" },
		{ points = 20, id = "ParolPin", label = "Parol pin" },
		{ points = 50, id = "BayaniTitle", label = "Bayani ng Pasko" },
	},
}
