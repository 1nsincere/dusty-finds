-- Critic.luau (ReplicatedStorage.Shared.Config.Critic)
-- Purpose: Don Kritiko, the travelling critic (Sean, Ace OK 2026-11-29). A major event: every EveryNthDay-th game day (never a
-- robber night) he visits every shop in turn, looks at the pedestals, scores the shop out of 100 and gives 1-5 stars; the stars
-- decide the pedestal mutations (Config/Mutations). The best shop is "Critic's Choice" until his next visit. Run by
-- EventService (event CriticVisit, kind "Critic") + CriticService (the tour). Config is data: tune timings, weights and lines here.
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by CriticService, CriticController, EventBannerController, tests.

local Critic = {
	Name = "Don Kritiko",
	EveryNthDay = 3, -- every 3rd game day (day % 3 == 0: day 3, 6, 9...), by day only (shop hours)
	NpcTemplate = "Grandpa", -- ServerStorage.NPCs.<name> until his own model exists (then ServerStorage.NPCs.DonKritiko)
	OwnModel = "DonKritiko",

	-- The tour (real seconds)
	ArriveFade = 0.8, -- he appears in front of each shop in a puff of gold
	LookSeconds = 2.6, -- at each pedestal he studies
	MaxPedestals = 3, -- he studies the 3 best pedestal items
	VerdictSeconds = 3.5, -- writing in his notepad before the verdict
	ShopTimeoutSeconds = 45, -- a shop he can't get round (blocked) is judged as it is after this long
	GreetRange = 12, -- studs: the owner's "Greet Don Kritiko" prompt

	-- Score out of 100 (CriticService.Score). Each part is 0..1 times its weight; the weights add up to 100.
	Weights = {
		exhibit = 45, -- the best MaxPedestals pedestal items: rarity, stars, Golden, compared with the owner's level
		full = 20, -- shelves + pedestals filled
		tidy = 10, -- no unopened boxes waiting at the door
		style = 10, -- paint / theme, skins
		present = 10, -- the owner is in the shop when he judges it
		greet = 5, -- the owner greeted him
	},
	BoxesForZeroTidy = 4, -- this many waiting boxes = no tidy points (linear)
	-- the rarity index (Config/Rarities: Common 1 .. Secret 8) that counts as "great" for a level: 2 + level / 6, 3..8
	GreatRarityBase = 2,
	GreatRarityPerLevel = 1 / 6,
	Stars = { 35, 50, 65, 80 }, -- score at or above each = 2, 3, 4, 5 stars (below the first = 1 star)

	-- What he says (English, Sean 2026-11-29; kid-friendly, a fussy but charming judge). {name} = the owner's display name.
	Greeting = "Good day! Let's have a look...",
	Thanks = "Ah, thank you, {name}! *tips hat*",
	EmptyPedestals = "Empty pedestals... how disappointing.",
	Writing = "*scribbles in notepad*",
	Remarks = { "Hmm...", "Interesting...", "Let me see...", "Ooh, what's this?", "*scribble scribble*", "Mmm, splendid..." },
	Reviews = {
		[1] = { "This shop needs some work, {name}. But I see potential!", "Rather empty... do better next time, my friend!" },
		[2] = { "A fine start! Put out more displays, {name}.", "Hmm, not bad. You can do better!" },
		[3] = { "A lovely shop, {name}! Your pedestals are well kept.", "Respectable! I shall return." },
		[4] = { "Magnificent! What a collection, {name}!", "Splendid! A true antique shop." },
		[5] = { "A MASTERPIECE! {name}, this is the finest shop in town!", "Perfection! I will never forget this visit!" },
	},
	ChoiceTitle = "⭐ CRITIC'S CHOICE", -- on the best shop's sign until his next visit
}

return Critic
