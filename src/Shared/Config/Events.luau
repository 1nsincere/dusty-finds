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
	-- early alerts (Sean, 2026-11-29: alerts, not an all-day countdown): a day event gets a toast about this long before its
	-- 1-minute warning chip; a night event gets "Tonight: ..." as the shops close.
	HeadsUpSeconds = 180,
}

-- The events. weight = how often it is picked (relative). kind = which rules EventService runs for it.
-- when = "day" (default: while the shops are open) or "night" (after closing, before the next morning, never on a robber night).
-- needsMarket = true: a day event that must end before the Warehouse Market closes (Shared.Hours.MARKET_CLOSE).
-- results = how the Top 3 card shows each player's score and count:
--   score: "cash" ($1,240) | "points" (1,240 pts) | "boxes" (2 boxes) | "rares" (3 Rare+ finds) | "stars" (4 stars)
--   count: "served" | "items" | "crates" | "rounds" (rounds won) | nil (not shown)
Events.List = {
	RushHour = {
		id = "RushHour",
		mood = "rush", -- screen glow + music (Events.Moods); VIP Rush uses it too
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
		-- VIP Rush (Sean, 2026-11-29): this share of Rush Hours are VIP: every customer is a Collector (they only look at Rare
		-- and up when there is any), no hot category, and every rush sale pays +vipBonus of its price on top
		vipChance = 0.25,
		vipType = "Collector",
		vipBonus = 0.25,
		vipName = "VIP Rush Hour",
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
		mood = "contest",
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
		mood = "playful",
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
		mood = "rush",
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
		mood = "playful",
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

-- Night events, batch B (Sean, 2026-11-29). Both never on a robber night (when = "night").
Events.List.GuessThePrice = {
	-- A restored item pops up for everyone (icon, name, stars, golden or not); everyone types ONE guess per round from
	-- anywhere (RequestGuessPrice). After each round the answer and the closest guess are shown. Points per round =
	-- 100 minus how far off you were in % (never below 0); the closest guess wins the round.
	id = "GuessThePrice",
	mood = "contest",
	kind = "Guess",
	name = "Guess the Price",
	icon = "💰",
	when = "night",
	weight = 1,
	minLevel = 1,
	warningSeconds = 45,
	rounds = 5,
	roundSeconds = 25, -- time to guess
	revealSeconds = 6, -- the answer shows before the next round
	lengthSeconds = 155, -- = rounds x (roundSeconds + revealSeconds)
	lastOrdersSeconds = 0,
	rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }, -- items picked from these (never the secret ones)
	goldenChance = 0.15, -- a round's item is Golden this often (worth 3x: a good trick question)
	maxGuess = 1000000, -- the server refuses anything above this
	results = { score = "points", count = "rounds" },
}

Events.List.ShootingStars = {
	-- Glowing stars fall around town; run through one to catch it. Every star caught is a GOLDEN CHARM: the next crate that
	-- arrives at your delivery spot (bought, free, reward or lost box) has double the Golden chance, one charm per crate.
	-- Charms live in server memory (they are lost if you leave the game; nothing is saved) and are capped at maxCharms.
	id = "ShootingStars",
	mood = "night",
	kind = "Stars",
	name = "Shooting Stars",
	icon = "🌠",
	when = "night",
	weight = 1,
	minLevel = 1,
	warningSeconds = 45,
	lengthSeconds = 120,
	lastOrdersSeconds = 0,
	starEverySeconds = 4, -- a new star falls this often (about 30 per event, shared by everyone)
	starLifeSeconds = 25, -- an uncaught star fades after this long
	fallSeconds = 1.5,
	catchStuds = 7, -- the server checks the player is this close when a star is touched
	scatterStuds = 10, -- stars land within this distance of a spot (the Lost Boxes spots, which are checked open ground)
	goldenMult = 2, -- a charm doubles the Golden chance of one crate
	maxCharms = 5,
	results = { score = "stars" },
}

-- Robber night heads-up (Sean, 2026-11-29): on a robber night (Config/Robber.EveryNthNight, the same rule as RobberService)
-- everyone gets a toast as the shops close, and a "ROBBER NIGHT" chip shows for this long. RobberService itself is unchanged.
Events.RobberHeadsUp = {
	showSeconds = 240, -- the robbers set off 20-150 s after closing (Config/Robber.StartDelay); keep the chip up a bit longer
	text = "🌙 Sneaky visitors are about tonight: stay near your shop!",
}

-- The results card: how many players are ranked on it.
-- Don Kritiko's visit (Sean, Ace OK 2026-11-29; Config/Critic): the MAJOR event. Never picked at random (weight 0): the scheduler
-- plans it on every Critic Day (game day % Critic.EveryNthDay == 0), BY DAY only (no `when`: inside shop hours). 5-minute warning so players
-- can prepare their pedestals; the Active part is his tour (CriticService), which ends the event early once every shop is judged.
-- Score = his score out of 100 for your shop, count = his stars. Top 3 card + "Critic's Choice" for the best shop.
Events.List.CriticVisit = {
	id = "CriticVisit",
	mood = "critic",
	kind = "Critic",
	name = "Don Kritiko's Visit",
	icon = "🎩",
	weight = 0,
	minLevel = 1,
	warningSeconds = 300,
	lengthSeconds = 420, -- the longest his tour may take (6 shops x ~45 s, with time to spare); usually it ends sooner
	lastOrdersSeconds = 0,
	results = { score = "points", count = "★" },
}

-- ADMIN EVENTS (Sean 2026-12-12, docs/39_Admin_Events_Plan.md). adminOnly = true: never picked by the daily schedule (weight 0), only
-- started from /admin > Events, on one server or on every server at the same moment (AdminEventService). Never sold for Robux.
Events.Admin = {
	Topic = "DF_AdminEvents", -- MessagingService topic
	LimitStore = "DF_AdminEventLimits", -- MemoryStore: what each player already got from an every-server run
	LimitSeconds = 3600, -- forgotten after this long
	MaxMessageAge = 60, -- seconds: an older message is ignored
	CooldownSeconds = 300, -- between two every-server starts (all admins together)
	MinWarningAll = 20, -- shortest warning for an every-server start
}

Events.List.CrateRain = {
	id = "CrateRain",
	adminOnly = true,
	mood = "playful",
	kind = "CrateRain",
	name = "Crate Rain",
	icon = "🌧️",
	weight = 0,
	minLevel = 1,
	warningSeconds = 60,
	lengthSeconds = 180,
	lastOrdersSeconds = 0,
	boxesPerPlayer = 4, -- boxes in total = this x players on the server...
	minBoxes = 12, -- ...but never fewer / more than this
	maxBoxes = 30,
	maxOut = 12, -- boxes lying around town at the same time
	maxPerPlayer = 3, -- = Economy.MaxWaitingBoxes: what fits on an empty delivery spot
	dropIntervalSeconds = 5,
	crateWeights = { { "Starter", 35 }, { "YardSale", 35 }, { "FleaMarket", 20 }, { "AntiqueDealer", 8 }, { "EstateSale", 2 } },
	goldenBoxes = 1, -- one box holds a Time Capsule, like Lost Boxes
	boxLabel = "📦 Free crate!",
	fallSeconds = 2,
	dropHeight = 70,
	grabStuds = 10,
	spots = Events.List.LostBoxes.spots,
	results = { score = "boxes" },
}

Events.List.DiscoFever = {
	id = "DiscoFever",
	adminOnly = true,
	mood = "disco",
	kind = "Disco",
	name = "Disco Fever",
	icon = "🕺",
	weight = 0,
	minLevel = 1,
	warningSeconds = 60,
	lengthSeconds = 180,
	lastOrdersSeconds = 0,
	mutation = "Disco", -- Config/Mutations id
	firstRollSeconds = 10,
	rollSeconds = 30, -- every this long each shop gets a roll...
	chance = 0.35, -- ...and this chance that one item on show turns Disco
	maxPerPlayer = 2,
	stage = Vector3.new(-118, 18.1, 30), -- wide flat part on the west side of the plaza: 14 studs free all round (DiscoController raycasts the real ground)
	dancers = 6,
	dancersReduced = 3,
	results = { score = "discos" },
}

-- Event info cards (Sean 2026-12-06, EventInfoCard / EventBannerController): what every player is told when an event is COMING
-- (from the heads-up) and when it STARTS, and again when they tap the event chip. Keep lines short: phones show them too.
--   tagline = one line under the name (what happens)
--   prepare = how to get ready (shown while it is coming)
--   todo    = what to do while it runs
--   reward  = what you get, besides the event XP (the XP line is built from Config/Economy.EventXp, so it never goes stale)
--   noXp    = true: no XP line (Robber Night is not a scored event)
-- Keyed by event id; "RushHourVip" is used for a VIP Rush, "RobberNight" for the robber-night heads-up.
Events.About = {
	RushHour = {
		tagline = "Customers flood into every shop!",
		prepare = { "Fill every empty shelf slot", "Shops level 3 and up get the rush" },
		todo = { "Stay at your till and serve fast", "🔥 Hot category items sell for +20%" },
		reward = "Extra sales money",
	},
	RushHourVip = {
		tagline = "Only Collectors come, and they pay +25%!",
		prepare = { "Put your Rare and better items out", "Fill every empty shelf slot" },
		todo = { "Serve the Collectors fast at your till", "Every sale pays +25% on top" },
		reward = "Big sales money",
	},
	RestorationContest = {
		tagline = "Restore as much as you can, as well as you can!",
		prepare = { "Open your boxes: have dirty items ready", "Go to your workbench" },
		todo = { "Finish restoring steps: each scores up to 100", "Careful, clean minigames score the most" },
		reward = "Bragging rights on the Top 3 card",
	},
	LostBoxes = {
		tagline = "5 free crates fall from the sky around town!",
		prepare = { "Open the boxes at your delivery spot", "A full delivery spot can't grab a box" },
		todo = { "Follow the light beams and the messages", "Reach a box first and press Grab", "One box is GOLDEN: extra rare items!" },
		reward = "Free crates for your shop",
	},
	CashierChallenge = {
		tagline = "Every checkout at your till scores points!",
		prepare = { "Fill your shelves so customers buy", "Stand at your cash counter" },
		todo = { "Give the right change, fast", "Fast and right first try = 3 points" },
		reward = "Bragging rights on the Top 3 card",
	},
	LuckyDelivery = {
		tagline = "Crates bought now find Rare+ twice as often!",
		prepare = { "Save some cash for crates", "Clear your delivery spot" },
		todo = { "Go to the Warehouse and buy crates", "Only crates bought during the event count" },
		reward = "Better odds for rare finds",
	},
	GuessThePrice = {
		tagline = "Guess what restored items sell for!",
		prepare = { "Play from anywhere: no need to move", "Think: rarity, stars, Golden" },
		todo = { "Type ONE price each round (5 rounds)", "The closer your guess, the more points", "Golden items are worth 3x!" },
		reward = "Bragging rights on the Top 3 card",
	},
	ShootingStars = {
		tagline = "Glowing stars fall around town tonight!",
		prepare = { "Head out into town", "Sprint to catch more stars" },
		todo = { "Follow the light beams to the stars", "Run through a star to catch it", "Each star = a Golden Charm (up to 5)" },
		reward = "Charms: your next crates get 2x Golden chance",
	},
	CriticVisit = {
		tagline = "Don Kritiko judges every shop's pedestals!",
		prepare = { "Put your best items on your pedestals", "Fill your shelves, open waiting boxes", "Be in your shop when he comes" },
		todo = { "Greet him when he walks into your shop", "His stars add mutations to your pedestals" },
		reward = "Stars, mutations and Critic's Choice",
	},
	CrateRain = {
		tagline = "Free crates rain down all over town!",
		prepare = { "Open the boxes at your delivery spot", "Head out into town" },
		todo = { "Follow the light beams", "Press Grab: up to 3 crates each", "One box is GOLDEN: extra rare items!" },
		reward = "Free crates for your shop",
	},
	DiscoFever = {
		tagline = "The disco is on! Items may turn DISCO!",
		prepare = { "Fill your shelves and pedestals", "More items on show, more to choose from" },
		todo = { "Keep items on show: up to 2 turn Disco", "Disco items sell for x2.25, for good", "Come dance at the plaza!" },
		reward = "The Disco mutation, only from this event",
	},
	RobberNight = {
		tagline = "Sneaky visitors may try to steal tonight!",
		prepare = { "Stay near your shop after closing", "A broom is in your backpack tonight" },
		todo = { "Spot one? Bonk it 3 times with the broom", "Lost an item? Claim it at the Tanod post" },
		reward = "Keep your items safe",
		noXp = true,
	},
}
Events.InfoCardSeconds = 15 -- the info card closes by itself after this long (or with its button)

-- Moods (Sean 2026-11-29): while an event is Active / LastOrders every player gets a soft glow round the screen edges in the mood's
-- colour (EventBannerController) and the mood's music (SoundController, Config/Sounds.MUSIC["event_" .. mood]), plus a short jingle
-- when it starts. The glow pulses at the start and again in the last orders. Reduce effects keeps it faint and still; the Music switch
-- in Settings turns the music off like any other.
Events.Moods = {
	rush = { color = Color3.fromRGB(255, 138, 61) }, -- Rush Hour, Cashier Challenge, VIP Rush: warm orange
	playful = { color = Color3.fromRGB(31, 194, 165) }, -- Lost Boxes, Lucky Delivery: teal
	contest = { color = Color3.fromRGB(170, 110, 255) }, -- Restoration Contest, Guess the Price: purple
	night = { color = Color3.fromRGB(120, 170, 255) }, -- Shooting Stars: starlight blue
	disco = { color = Color3.fromRGB(255, 92, 205) }, -- Disco Fever: hot pink
	critic = { color = Color3.fromRGB(255, 205, 90) }, -- Don Kritiko's visit: gold
}
Events.GlowTransparency = { idle = 0.3, pulse = 0 } -- the edge glow: resting / brightest (1 = invisible). Sean 2026-11-29: was 0.55 / 0.2, too faint

Events.TopCount = 3
Events.CardSeconds = 12 -- the card closes by itself after this long (or with its button)

return Events
