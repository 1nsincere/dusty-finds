-- Robber.luau (ReplicatedStorage.Shared.Config.Robber)
-- Purpose: every number of the night robber (WP8/WP9, docs/14_Robber_Design.md): when they come, how many, what they target,
-- how the owner shoos them and what happens to a stolen item. Config is data: tune here, never in RobberService.
-- Owner: Dev 2 (Dwayne) / Dev 1 (Ace). Depends on: nothing. Read by Server/Services/RobberService and Tests/RobberCheck.
-- Times are REAL seconds (the game clock runs a 30 minute day, so "game minutes" would be far too short).

local Robber = {
	-- When: every EveryNthNight-th night (night N starts at closing time of game day N), a few robbers in total, each at a different shop.
	EveryNthNight = 2,
	RobbersPerNight = { 1, 3 }, -- random per robber night, capped by the number of eligible shops online
	StartDelay = { 20, 150 }, -- seconds after closing before each robber sets off (random each, so they don't arrive together)
	MinLevel = 3, -- never for brand new players (their first sessions)
	MinStealable = 2, -- a shop needs at least this many items on shelves / pedestals (the last item is never taken)

	-- What: weighted pick among items on display. Pedestal ("flex") items attract robbers more than shelf items.
	TargetWeights = { Exhibit = 3, Display = 1 },

	-- The visit
	WarnSeconds = 0, -- no loitering in the street: the robber sets off the moment the toast shows (suspense, Ace 2026-11-27)
	WalkSpeed = 22, -- SPRINTING (once spotted): nearly as fast as a player sprint (26), faster than a walk (16)
	-- A thief that feels real (Ace 2026-12-06): it SNEAKS in (slow, stops now and then to look around), the owner has a fair chance to
	-- get back, and it bolts at WalkSpeed the moment the owner comes within SpotRange studs of it.
	SneakSpeed = 11,
	SpotRange = 45,
	LookAroundEvery = { 2.5, 4.5 }, -- seconds between two "looks around" while sneaking
	LookAroundSeconds = 0.9, -- how long one look (left, right, front) takes; it stands still for it
	LockpickSeconds = 2.4, -- it kneels at the shutter and picks the lock (3 clicks) before the shutter creaks up
	PeekSeconds = 0.8, -- a peek inside before it steps in
	FleeGiveUpSeconds = 16, -- an escape that is stuck this long ends in a puff of smoke (it never freezes in place for good)
	FleeSpeed = 20, -- running away: faster than walking (16) so the owner must SPRINT (26) to catch up, but never faster than a sprint
	BreachSeconds = 8, -- the shutter stays lifted this long for the robber (HoursService.Breach)
	GrabSeconds = 2, -- a quick snatch from the shelf: the owner has to be fast to catch them red-handed
	-- Escape: the robber runs to the nearest CANAL bank (canal-level corners of Config/Townsfolk routes, y below CanalMaxY) it can path to.
	-- Candidates are tried nearest first; none reachable (or too long a run) = it runs for the street like before.
	CanalMaxY = 6,
	CanalCandidates = 8,
	CanalMaxRunStuds = 260,
	LeaveGiveUpSeconds = 40, -- an owner-less / stuck robber is removed after this long
	NpcTemplate = "Teen", -- ServerStorage.NPCs.<name> used as the robber's body (first template is used if missing)
	DisplayName = "Sneaky Visitor", -- kid friendly: no "robber" word on screen

	-- How many broom bonks send a robber off (it drops the item). Sean 2026-11-29: the "Shoo!" prompt is gone, only the broom works.
	ShooHits = 3,

	-- The broom you swing (Sean, Dwayne + Ace OK 2026-11-29). A Tool in every player's backpack on robber nights (taken away when
	-- the shops open). Click / tap to swing; the server checks owner, distance and cooldown. Every bonk makes the robber stumble
	-- (frozen in place) for StunSeconds, and it runs SlowPerHit slower afterwards, so the owner can catch up for the next bonk.
	-- Sean 2026-11-29 ("it can't be hit"): reach 9 -> 12, stun 1.2 -> 2 s, + the slow-down and the "Get closer!" hint.
	Broom = {
		ToolName = "Broom", -- Sean 2026-11-29: was "Walis Tambo"
		Range = 12, -- studs from your root to the robber's root (server check; generous for lag and a running target)
		HintRange = 30, -- a swing that misses but is this close says "Get closer!"
		Cooldown = 0.45, -- seconds between swings
		StunSeconds = 2,
		SlowPerHit = 0.85, -- the robber's speed is multiplied by this after each bonk (20 -> 17 -> 14.5)
	},
	MarkerMaxDistance = 400, -- studs: the arrow over a robber shows through walls up to this far

	-- What the sneaky visitor says (a speech bubble over its head, kid friendly) and sounds like (3D, everyone near hears them).
	-- Sounds: same library as the rest of the game (Pro Sound Effects / the game's own ids); swap an id freely after listening in Play.
	Lines = {
		lockpick = { "Psst... quiet!", "Hehe...", "Shhh..." },
		spotted = { "Uh oh!", "Yikes!", "Run!" },
		eye = { "Ooh, shiny!", "That one!", "Mine..." },
		grab = { "Mine now!", "Hehe, got it!", "Finders keepers!" },
		bonk = { "Ow!", "Oof!", "Ouch!", "Hey!" },
		shoo = { "Aaah!", "I'm leaving!", "Not fair!" },
		flee = { "Bye bye!", "Catch me!" },
	},
	Sounds = {
		lockpick = { id = 9118827379, volume = 0.6, pitch = { 1.3, 1.5 }, stopAfter = 0.9, range = 60 }, -- a crisp metallic click
		creak = { id = 9120839010, volume = 0.8, range = 90 }, -- the shutter creaks up (wood creak, 2 s)
		grab = { id = 9113849583, volume = 0.6, pitch = { 1.3, 1.4 }, range = 70 }, -- coins jingle: the loot goes in the sack
		bonk = { id = 9113591001, volume = 0.9, pitch = { 1.5, 1.7 }, range = 80 }, -- a wooden bonk on the head
		splash = { id = 9125703162, volume = 0.9, range = 90 }, -- it dives into the canal
		whistle = { id = 9117261163, volume = 0.9, range = 140 }, -- the Tanod blows the whistle when one escapes
	},

	-- If the robber escapes with the item: it is "Stolen" (server memory only, nothing saved) and waits at the Tanod post.
	RecoverySeconds = 240,
	LongRecoverySeconds = 420, -- items of LongRarities get a longer window
	LongRarities = { "Epic", "Legendary", "Mythic", "Secret" },
	FeeFraction = 0.15, -- reclaim fee = this fraction of the item's quick-sell price...
	FeeMin = 5, -- ...but never less than this
	Post = {
		Name = "TanodPost",
		-- Sean 2026-11-29: inside the Depot, at the ticket booth in the middle of the back wall (was the plaza, -130, 21, -58).
		-- Hidden = the post itself is invisible (the booth is the post); only its label and "Claim lost item" prompt show.
		Position = Vector3.new(-196, 22, 157),
		Hidden = true,
		Label = "Tanod: Lost & Found",
		Where = "in the Depot", -- used in the messages: "Find the Tanod post <Where>"
	},
}

return Robber
