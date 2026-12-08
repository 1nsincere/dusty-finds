-- Intro.luau (ReplicatedStorage.Shared.Config.Intro)
-- Purpose: data for the new-player intro "The Last Lantern" (docs/24): beat numbers, the pedestal rule, the safety timeout,
-- Lola Idang's lines and the season table. Config is data: change words and seasons here, never in the services.
-- Owner: Dev 1 (Ace). Read by: IntroService (server), IntroController (client), IntroCheck.

local Intro = {}

-- The beats in order. The client reports "beat N done" (RequestIntroBeat); the server accepts only saved beat + 1.
Intro.Beat = {
	Skip = 0, -- the player skipped (or the safety timeout): finish quietly
	Sea = 1, -- the boat opening was seen
	Pier = 2, -- reached the pier and met Lola: the server hands over the LastLantern (dirty)
	Restored = 3, -- the lantern is restored (the server checks the item)
	Placed = 4, -- the lantern is on the Heart of the Town (the server checks the distance)
	Done = 5, -- welcome home: the intro never shows again, the tutorial takes over
}
Intro.LAST_BEAT = 5

Intro.ItemId = "LastLantern"
Intro.PedestalPath = { "Intro", "Plaza", "HeartPedestal" } -- under workspace (Studio objects, docs/24 section 5)
Intro.PedestalRange = 12 -- studs: how close the player must stand to place the lantern
Intro.TimeoutSeconds = 420 -- after the first beat: if the intro is still not done, finish it quietly (covers the walk + restore)

-- Lola Idang's look (NpcKit person; looks come from ReplicatedStorage.Assets.Townsfolk)
Intro.Lola = { key = "LolaIdang", name = "Lola Idang", look = "Grandpa", skin = Color3.fromRGB(176, 120, 82),
	shirt = Color3.fromRGB(190, 150, 200), scale = 0.95, walk = 6 }
-- Studio objects under workspace.Intro (tools/studio/BuildIntroSet.luau)
Intro.PierArrival = "PierArrival"
Intro.LolaSpot = "LolaSpot"
-- the town while it is dark (client only): a cold, dim colour grade; the lamps are switched off locally
Intro.Dark = { Brightness = -0.18, Contrast = 0.1, Saturation = -0.55, TintColor = Color3.fromRGB(150, 170, 220) }
Intro.DarkAtNightBrightness = 0.08 -- used instead of Dark.Brightness when the game clock is already night
-- beat 1, the sea: the boat glides up the open lane south of the Lagoon pier (water surface y 2) and stops by its end;
-- townGlow = where the town's last light flickers out (above the plaza)
Intro.Sea = { from = Vector3.new(-10, 2.4, -640), to = Vector3.new(-10, 2.4, -410), seconds = 13, townGlow = Vector3.new(-80, 45, -18) }
-- the light wave after the lantern is placed (docs/24 "Wow 2"): how fast it spreads and how long the lamps stay lit
Intro.Wave = { studsPerSecond = 140, holdSeconds = 6 }
Intro.SkipStars = 3 -- a skipped intro still gives the lantern, already restored, at this many stars

-- Lola Idang (Taglish, short, kid-readable; memory "NPC dialogue style")
Intro.Lines = {
	Pier = {
		"Ay, a visitor! Kawawa naman, you came on a dark night.",
		"This lantern once lit the whole town. When it broke, everything went dark.",
		"Nobody here knows how to fix old things anymore… but you look like you might.",
	},
	ToShop = "Come, there's an empty shop up the road. Its workbench still works!",
	AtBench = "Here! Fix it on the workbench. Dahan-dahan lang, ha. Old things are shy.",
	RestoreStart = "Dahan-dahan lang, ha. Old things are shy.",
	Reflection = "Sabi ng Lolo ko… the lantern shows the face of its next keeper.",
	Walk = "Sa plaza! The old stone heart is waiting.",
	End = "Old things just need new hands. Welcome home, Keeper.",
	Opening = { "Every old thing has a story.", "Some are just waiting for the right hands." },
	TornPage = "…the other lights are still out there.",
}

-- What the light wave also lights, and Lola's extra line, by date. The shortest matching range wins (New Year inside
-- Pasko). Dates wrap over New Year like Config/Seasons. `tag` = CollectionService tag on the season's decor (IntroSeason_<Id>).
Intro.Seasons = {
	{ id = "NewYear", fromMonth = 12, fromDay = 30, toMonth = 1, toDay = 1, tag = "IntroSeason_NewYear", line = "A new year, a new keeper!" },
	{ id = "Pasko", fromMonth = 12, fromDay = 1, toMonth = 1, toDay = 6, tag = "IntroSeason_Pasko", line = "Just in time for Noche Buena!" },
}
Intro.DefaultSeason = { id = "Default", line = "The town remembers you now." }

return Intro
