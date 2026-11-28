-- Events.luau (ReplicatedStorage.Shared.Config.Events)
-- Purpose: every number of the mini events (docs/11_Mini_Events_Plan.md): the once-a-day schedule and each event's rules.
-- Config is data: tune here, never in EventService. Adding a new event = a new entry in Events.List (plus its effect code).
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by Server/Services/EventService, Server/Services/CustomerService,
-- Server/Events/LostBoxes, Client/Controllers/EventBannerController and Server/Tests/EventCheck.
-- Times are REAL seconds (the game clock runs a 30 minute day; shops are open about 21 real minutes of it).

local Events = {}

-- The schedule: ONE mini event per in-game day (Sean, 2026-11-29: the night robber already comes every other night,
-- more would be overwhelming). Each morning the server picks an event and rolls a random start time for its warning: a day
-- event between "FirstDelaySeconds after the shops open" and the latest time it still ends before closing; a night event
-- between "NightDelaySeconds after closing" and the latest time it still ends before the next morning (5:00).
Events.Schedule = {
	FirstDelaySeconds = 90, -- after the shops open: players restock after the night first
	NightDelaySeconds = 30, -- night events: after closing, so the shutters are down and the last customers are out first
	CloseMarginSeconds = 15, -- extra room before closing, on top of the event's own warning + length + last orders
	NoRepeat = true, -- never the same event two days in a row (when there is more than one)
}

-- The events. weight = how often it is picked (relative). kind = which rules EventService runs for it.
-- when = "day" (default: while the shops are open) or "night" (after closing, before the next morning, never on a robber night).
-- needsMarket = true: a day event that must end before the Warehouse Market closes (Shared.Hours.MARKET_CLOSE).
-- results = how the Top 3 card shows each player's score and count:
--   score: "cash" ($1,240) | "points" (1,240 pts) | "boxes" (2 boxes) | "rares" (3 Rare+ finds)
--   count: "served" | "items" | "crates" | nil (not shown)
Events.List = {
	RushHour = {
		id = "RushHour",
		kind = "Rush",
		name = "Rush Hour",
		icon = "🛎️",
		weight = 1,
		minLevel = 3, -- shops of players below this level are not flooded (they still see the chip and the results)
		warningSeconds = 60, -- the chip counts down so players can fill their shelves
		lengthSeconds = 150, -- customers flood in
		lastOrdersSeconds = 30, -- no new rush customers; the ones inside can still pay, then the Top 3 card
		-- during the rush (only shops of players at minLevel or above):
		spawnMult = 0.3, -- seconds between arrivals x this (30 s -> 9 s)
		extraCustomers = 2, -- more customers fit in the shop at once (3 -> 5, Showroom 5 -> 7)
		-- hot category: one random wish category for this rush ("Everyone wants Toys!")
		hotWishChance = 0.6, -- this share of rush customers wish for the hot category
		hotBonus = 0.2, -- selling an item of the hot category to a rush customer pays +20% of its price on top
		results = { score = "cash", count = "served" },
	},

	-- Sean, 2026-11-29: restore as much as you can, as well as you can. Points = the score (0-100) of every restoration step
	-- FINISHED during the contest (per step, not per item: half-restoring a pile beforehand and finishing it all at the start
	-- gains nothing). The step score comes from the player's minigame like all restoration; the server's minimum step times
	-- (Economy.MinStepSeconds) stop anyone going faster. No money prize: bragging rights on the Top 3 card.
	-- when = "night" (Sean, 2026-11-29): it runs after closing, when no customers come, so players can focus on restoring.
	-- Never on a robber night (Config/Robber.EveryNthNight): if the day's pick is the contest and that night has a robber,
	-- the scheduler picks a daytime event instead.
	RestorationContest = {
		id = "RestorationContest",
		kind = "Contest",
		name = "Restoration Contest",
		icon = "🛠️",
		when = "night",
		weight = 1,
		minLevel = 1,
		warningSeconds = 60, -- "get your dirty items ready"
		lengthSeconds = 180,
		lastOrdersSeconds = 0,
		results = { score = "points", count = "items" },
	},

	-- Sean, 2026-11-29: one box for EACH paid crate falls from the sky, ONE BY ONE (in a random order), at a random spot around
	-- town; everyone gets a toast saying where. The first player to reach a landed box and press Grab gets that crate free at
	-- their delivery spot (ShipmentService.GrantCrate, so the "clear the delivery spot" rule applies: a full spot can't grab and
	-- the box stays). Any level may grab any box; no limit per player. Boxes nobody grabbed vanish at the end.
	LostBoxes = {
		id = "LostBoxes",
		kind = "LostBoxes",
		name = "Lost Boxes",
		icon = "📦",
		weight = 1,
		minLevel = 1,
		warningSeconds = 60, -- "make room at your delivery spot"
		lengthSeconds = 150, -- boxes drop at 0, 20, 40, 60, 80 s: the last one still has 70 s to be found
		lastOrdersSeconds = 0,
		crates = { "Starter", "YardSale", "FleaMarket", "AntiqueDealer", "EstateSale" }, -- one box each (5 boxes)
		-- Golden Box (Sean, 2026-11-29): this many of the boxes (random) are golden: gold beam + sparkles, and the crate always
		-- holds a Time Capsule (2 bonus Rare / Epic / Legendary items, ShipmentService.MaybeAddTimeCapsule)
		goldenBoxes = 1,
		respectCrateLevel = false, -- Sean, 2026-11-29: anyone of any level may grab any box (true = needs the crate's level)
		dropIntervalSeconds = 20, -- one box falls every this many seconds
		fallSeconds = 2, -- how long a box takes to fall; it can be grabbed once it has landed
		dropHeight = 70, -- studs above the ground it falls from
		grabStuds = 10, -- the Grab prompt's reach (the server checks the distance again)
		-- Where boxes may land: open ground, reachable on foot from the shops (checked in Studio 2026-11-29: ray to the ground,
		-- nothing solid around, a path from Plot1's exit). pos = the ground under the box; name = the "fell ..." toast.
		spots = {
			{ pos = Vector3.new(-15, 18.2, 30), name = "by the banana cue cart" },
			{ pos = Vector3.new(-133, 18.1, 18), name = "by the taho cart" },
			{ pos = Vector3.new(-98, 18.2, -53), name = "by the fishball cart" },
			{ pos = Vector3.new(-62, 18.2, 53), name = "by the barbecue cart" },
			{ pos = Vector3.new(-80, 18.4, 30), name = "in the middle of the plaza" },
			{ pos = Vector3.new(-194, 9.2, 270), name = "in the park" },
			{ pos = Vector3.new(-201, 9.2, 232), name = "in the park, by the benches" },
			{ pos = Vector3.new(-11, 4.9, 243), name = "in the Warehouse Market, by Supply" },
			{ pos = Vector3.new(-89, 4.9, 243), name = "in the Warehouse Market, by the Skins Booth" },
			{ pos = Vector3.new(17.3, 8.5, 42.2), name = "on the street by shop 1" },
			{ pos = Vector3.new(46, 8.5, -97), name = "on the street by shop 2" },
			{ pos = Vector3.new(28, 8.5, 164), name = "on the street by shop 3" },
			{ pos = Vector3.new(-164, 8.5, -181), name = "on the street by shop 4" },
			{ pos = Vector3.new(-131, 8.5, -107), name = "on the street by shop 6" },
			{ pos = Vector3.new(-39, 8.8, -268), name = "by the sari-sari store" },
		},
		results = { score = "boxes" },
	},

	-- Sean, 2026-11-29: every till checkout scores (CashierService mood: super fast right change, right first try, right after
	-- a mistake, angry). Customers come a bit faster so there is till work. Last orders: the line can still be served.
	CashierChallenge = {
		id = "CashierChallenge",
		kind = "Cashier",
		name = "Cashier Challenge",
		icon = "🧾",
		weight = 1,
		minLevel = 1,
		warningSeconds = 60, -- "fill your shelves, get ready at the till"
		lengthSeconds = 180,
		lastOrdersSeconds = 20,
		spawnMult = 0.6, -- customers come this much faster (x0.6 the wait)
		extraCustomers = 0,
		tillPoints = { Delighted = 3, Happy = 2, Upset = 1, Angry = 0 }, -- by the till's mood (CashierService.Judge)
		results = { score = "points", count = "served" },
	},

	-- Sean, 2026-11-29: crates BOUGHT at the Warehouse during the event roll Rare and better twice as often (Common and Uncommon
	-- give up the difference; the special pulls (Relic, Mythic, Secret) are unchanged). Only while the Warehouse Market is open.
	LuckyDelivery = {
		id = "LuckyDelivery",
		kind = "Lucky",
		name = "Lucky Delivery",
		icon = "🍀",
		weight = 1,
		minLevel = 1,
		needsMarket = true, -- runs only while the Warehouse Market is open (it closes before the shops)
		warningSeconds = 60, -- "head to the Warehouse"
		lengthSeconds = 180,
		lastOrdersSeconds = 0,
		rareMult = 2, -- Rare and up: odds x this
		results = { score = "rares", count = "crates" },
	},
}

-- Robber night heads-up (Sean, 2026-11-29): on a robber night (Config/Robber.EveryNthNight, the same rule as RobberService)
-- everyone gets a toast as the shops close, and a "ROBBER NIGHT" chip shows for this long. RobberService itself is unchanged.
Events.RobberHeadsUp = {
	showSeconds = 240, -- the robbers set off 20-150 s after closing (Config/Robber.StartDelay); keep the chip up a bit longer
	text = "🌙 Sneaky visitors are about tonight: stay near your shop!",
}

-- The results card: how many players are ranked on it.
Events.TopCount = 3
Events.CardSeconds = 12 -- the card closes by itself after this long (or with its button)

return Events
