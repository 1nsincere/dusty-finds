-- Sounds.luau (ReplicatedStorage.Shared.Config.Sounds)
-- Purpose: every music track, ambience loop and sound effect the game plays, as data (ids, volumes, pitch).
-- Owner: Dev 1 (Ace). Read by Client/Controllers/SoundController.luau only (client-side audio, no gameplay).
-- All ids are Roblox-licensed library audio (APM / DistroKid Official / Pro Sound Effects) that any experience may use,
-- checked to load in this place on 2026-11-20. To swap a sound, change its id here; nothing else needs to change.

local Sounds = {}

-- Mix levels (multiplied with each sound's own volume). The Settings switches turn music / sfx fully off.
-- 2026-12: music 0.10 -> 0.06 (Ace + Claude): "hidden layer" level — you feel the vibe, you don't notice the song.
-- Loud vocal covers also get their own per-track vol below, so no single track jumps out of the mix.
Sounds.MIX = { music = 0.06, ambience = 0.22, sfx = 0.6 }

-- Music: a cozy shop playlist by day, a calmer one at night (follows the LightingController clock). Shuffled, crossfaded.
Sounds.MUSIC = {
	day = {
		{ id = 121736147160985, name = "Lofi Bakery R&B" },
		{ id = 71518458210800, name = "Cat Coffee Lofi" },
		{ id = 1839578771, name = "Charming View Ukulele" },
	},
	night = {
		{ id = 130654070538280, name = "Quiet Bakery R&B" },
		{ id = 85570715947607, name = "Desert Calm" },
		{ id = 126675971380853, name = "Violin Cat Hush" },
	},
	-- inside any shop (standing over a plot's Floor): a light jazz / sax store playlist, day or night
	shop = {
		{ id = 93549862426122, name = "Get it Down Smoothly" },
		{ id = 102651414325854, name = "Sax Tocando MPB N° 17" },
		{ id = 9044636195, name = "Salute-In-Jazz" },
	},
	-- Pasko (Dec 1 - Jan 6, ChristmasUi.IsActive): chill lo-fi / R&B / cafe-jazz Christmas instead of day / night / shop (SoundController.wanted).
	-- Slow and soft on purpose, shop mix the mellowest. Picked by title from Roblox's free Creator Store audio (APM / Distrokid); swap ids freely.
	-- 2026-12: rebuilt (Claude + Ace). Recognizable Christmas classics (APM / Distrokid covers) blended with the
	-- normal day / night / shop tracks, so the season comes and goes instead of feeling like an all-Christmas template.
	-- A track may carry its own vol (0..1): loud vocal covers are tamed individually so they sit at the same
	-- perceived level as the quiet lo-fi tracks. Omit vol for tracks that are fine as they are.
	pasko_day = {
		{ id = 1839945406, name = "Jingle Bells (Jazz Piano)", vol = 0.7 },
		{ id = 126581776407944, name = "Here Comes Santa Claus", vol = 0.55 },
		{ id = 1838667168, name = "We Wish You A Merry Christmas (Instrumental)", vol = 0.7 },
		{ id = 1835649208, name = "Feliz Navidad", vol = 0.55 },
		{ id = 9038476117, name = "Last Christmas", vol = 0.55 },
		{ id = 1841342574, name = "Santa Claus is Coming", vol = 0.55 },
		-- normal day vibes mixed in
		{ id = 121736147160985, name = "Lofi Bakery R&B" },
		{ id = 71518458210800, name = "Cat Coffee Lofi" },
		{ id = 1839578771, name = "Charming View Ukulele" },
	},
	pasko_night = {
		{ id = 1840798025, name = "Silent Night" },
		{ id = 1840028720, name = "Wishing You a Merry Christmas (Solo Piano)" },
		{ id = 1838667447, name = "Carol Of The Bells (Bells Only)" },
		{ id = 1836686862, name = "Xmas Winter" },
		-- normal night vibes mixed in
		{ id = 130654070538280, name = "Quiet Bakery R&B" },
		{ id = 85570715947607, name = "Desert Calm" },
		{ id = 126675971380853, name = "Violin Cat Hush" },
	},
	pasko_shop = {
		{ id = 1846489582, name = "Jingle Bells", vol = 0.55 },
		{ id = 1839945368, name = "Deck the Halls (Jazz Swing)", vol = 0.7 },
		{ id = 9047799692, name = "We Wish You A Merry Xmas (Instrumental)", vol = 0.7 },
		{ id = 140633727133993, name = "Christmas Café Swing", vol = 0.75 },
		-- normal shop jazz mixed in
		{ id = 93549862426122, name = "Get it Down Smoothly" },
		{ id = 102651414325854, name = "Sax Tocando MPB N° 17" },
		{ id = 9044636195, name = "Salute-In-Jazz" },
	},
	-- mini event music (Sean 2026-11-29, Config/Events.Moods): plays for everyone while an event is on, then the normal music returns.
	-- All APM Music (Roblox-licensed), picked by their descriptions.
	event_rush = {
		{ id = 1842185278, name = "Happy Moves" }, -- quirky jolly pop
		{ id = 1842314686, name = "Team Work (a)" }, -- energy, action and achievement
	},
	event_playful = {
		{ id = 1839885864, name = "Silly Things" }, -- whimsical, lighthearted
		{ id = 1841004403, name = "Feels Easy (a)" },
	},
	event_contest = {
		{ id = 1840083247, name = "Time To Answer" }, -- tension with ticking
		{ id = 1839853328, name = "Open Question (a)" }, -- simple repetitive motif
	},
	event_night = {
		{ id = 1836657352, name = "Floating On Air 60" },
		{ id = 1836590460, name = "Spellbound 60" },
	},
	event_disco = { -- Disco Fever (admin event); free Creator Store audio (Distrokid), picked by title: swap ids freely
		{ id = 105824179866430, name = "Dance All Night (Xanadu Remix)" },
		{ id = 111201604252205, name = "We Are One (Palladium Remix)" },
	},
	event_critic = { -- Don Kritiko's visit: posh and elegant
		{ id = 9046646748, name = "Solo Harpsichord - Cavatina (Style Of Mozart)" },
		{ id = 9045322252, name = "Moonlight Dance" }, -- piano and strings
	},
	-- ShinShin's House (Config/Zones.ShinShin): her own warm neo-soul / R&B playlist while you're on her lot (Ace, 2026-12-04).
	-- Free Creator Store audio (Distrokid), picked by title for an Olivia Dean-style mood; swap ids freely.
	shinshin = {
		{ id = 115679143227996, name = "Romantic R&B Stay a Little Longer" },
		{ id = 125218714550208, name = "Neo Soul Quiet Resolve" },
		{ id = 72206308207183, name = "Candlelight Confessions" },
		{ id = 112506815736724, name = "One Last Slow Dance" },
		{ id = 118966222596866, name = "Funky R&B Make It Look Easy Soul Groove" },
		{ id = 104642778035284, name = "Uthando soul love pop 2025" },
	},
	crossfade = 4, -- seconds
	nightFrom = 18.5, -- clock hours: night playlist + night ambience between these
	nightTo = 5.5,
}

-- Ambience: town by day (birds, quiet street), crickets at night; gentle waves heard near the lagoon only (3D).
Sounds.AMBIENCE = {
	day = { id = 9117064941, volume = 0.8 },
	night = { id = 9112764040, volume = 0.9 },
	waves = { id = 78025480791776, volume = 0.9, position = Vector3.new(-50, 2, -380), range = 140 },
}

-- Town life (2026-12, Claude + Ace): rare, quiet, DISTANT one-shots that make the town feel alive without anyone
-- consciously noticing. One sound every TOWN_GAP seconds on average (never two at once), through the ambience
-- group (so the Settings music switch mutes them too), muffled to 30% indoors like the ambience.
-- when = "day" / "night" / "morning" (a morning-only sound, e.g. the rooster). start = skip into the clip; stopAfter = cut.
-- Volumes are LOW on purpose: the goal is "the vibe is there", not "a sound happened". Swap ids freely.
Sounds.TOWN_GAP = { 40, 100 } -- seconds between one-shots (random in this range)
Sounds.TOWN = {
	{ id = 9114295857, name = "kids", volume = 0.2, when = "day", start = 2, stopAfter = 12 }, -- distant kids playing (Pro Sound Effects)
	{ id = 9120749869, name = "chimes", volume = 0.25, when = "day", stopAfter = 4 }, -- a soft wind chime (Pro Sound Effects)
	{ id = 118653062220935, name = "rooster", volume = 0.2, when = "morning" }, -- a far-off rooster: Filipino town mornings
	{ id = 8678449977, name = "dog", volume = 0.18, when = "night", stopAfter = 6 }, -- a distant dog barking
	{ id = 9112759347, name = "nightTown", volume = 0.15, when = "night", start = 3, stopAfter = 12 }, -- far-off street life at night
}

-- Effects. pitch = { min, max } gives a little variation so repeats don't sound robotic.
Sounds.SFX = {
	click = { id = 9125654847, volume = 0.35, pitch = { 1.35, 1.5 } }, -- every UI button
	coins = { id = 9113849583, volume = 0.7, pitch = { 1.0, 1.1 } }, -- a sale
	purchase = { id = 9113849583, volume = 0.55, pitch = { 0.85, 0.9 } }, -- bought an upgrade / crate
	levelUp = { id = 9113849583, volume = 0.6, pitch = { 1.3, 1.35 } }, -- short happy "cha-ching" (the game's coin sound, higher); was the church-bell id 9044739323
	-- item fully restored. Was 9044739323 (sounded like a church bell, Ace 2026-11-25); now a soft magical UI shimmer.
	-- Not yet heard by Claude: if it is too loud or wrong, swap the id (the old bell id is above).
	restored = { id = 77566342592571, volume = 0.5, pitch = { 1.0, 1.1 } },
	reveal = { id = 9120217544, volume = 0.45, pitch = { 1.1, 1.2 } }, -- box opened / rare find
	stepDone = { id = 9120217544, volume = 0.35, pitch = { 1.5, 1.6 } }, -- one restoration step finished
	boxOpen = { id = 9114054266, volume = 0.7 },
	delivery = { id = 9113578876, volume = 0.6 },
	doorbell = { id = 9125935023, volume = 0.55, rolloff = 60 }, -- 3D: a customer walks in
	snap = { id = 9113591001, volume = 0.6, pitch = { 1.2, 1.3 } }, -- part fits its socket
	-- unboxing (UnboxingKit): the crate thumps get higher and harder with every tap, then a big pop and a rising reveal.
	-- Same library ids the game already uses (box wiggle / box open / reveal), only pitched differently.
	unboxTap1 = { id = 9113591001, volume = 0.5, pitch = { 0.7, 0.75 } },
	unboxTap2 = { id = 9113591001, volume = 0.6, pitch = { 0.85, 0.9 } },
	unboxTap3 = { id = 9113591001, volume = 0.7, pitch = { 1.0, 1.05 } },
	unboxTap4 = { id = 9113591001, volume = 0.8, pitch = { 1.15, 1.2 } },
	unboxLand = { id = 9113591001, volume = 0.7, pitch = { 0.45, 0.5 } }, -- the crate lands: a deep thud
	unboxCrack = { id = 9113591001, volume = 0.9, pitch = { 0.55, 0.6 } }, -- wood cracking open (deep snap)
	unboxShimmer = { id = 77566342592571, volume = 0.5, pitch = { 1.25, 1.35 } }, -- magical shimmer as the light pours out
	unboxBurst = { id = 9114054266, volume = 0.9, pitch = { 0.9, 0.95 } },
	unboxReveal = { id = 9120217544, volume = 0.6, pitch = { 0.95, 1.0 } },
	hover = { id = 9113591001, volume = 0.18, pitch = { 1.7, 1.9 } }, -- menu hover: a soft high wooden tick (own sound, so it differs from click)
	pick = { id = 9125654847, volume = 0.45, pitch = { 1.0, 1.1 } }, -- picked up a loose part
	wrong = { id = 9125654847, volume = 0.6, pitch = { 0.6, 0.65 } }, -- wrong socket
	-- the sneaky visitor warning (RobberService "Robber" notify kind): a short red-alert beeping.
	-- The library clip is 27 s; stopAfter cuts it to 3 s so it rings like a door alarm, not a fire drill.
	robberAlert = { id = 9118113271, volume = 0.8, pitch = { 1.1, 1.2 }, stopAfter = 3 },
	-- a mini event starts (EventBannerController): a short bright funk sting (APM "J Funk (sting)", 4 s)
	eventStart = { id = 1839982934, volume = 0.7 },
	-- a mini event is coming (the heads-up toast + the 1-minute warning chip): bright chimes (APM "Space Chimes"), cut to 3 s
	eventWarning = { id = 1839901334, volume = 0.7, stopAfter = 3 },
	-- the Founder joins the server (FounderArrivalController): a short royal fanfare (APM "Four Short Fanfare Bridges 3")
	founderFanfare = { id = 1838583668, volume = 0.8 },
	-- the ALAS logo (AlasArrivalController): ids the game already uses, pitched low and cold. Nobody has listened yet.
	alasSlash = { id = 9125654847, volume = 0.7, pitch = { 1.6, 1.6 } },
	alasImpact = { id = 9125485591, volume = 0.8, pitch = { 0.45, 0.45 }, stopAfter = 2.5 },
	alasGlint = { id = 9120217544, volume = 0.5, pitch = { 0.7, 0.7 } },
	-- notifications (Config/Notifications, docs/19, 2026-12-07). Picked by Claude from ids the game already uses, pitched
	-- per meaning; nobody has listened yet. Ace / Sean: audition with DevTools notifytest and swap ids freely.
	-- dev announcements (Sean 2026-12-09): one soft sound per kind (Config/Announce.Styles[...].sound), quieter than eventWarning
	announceInfo = { id = 9125485591, volume = 0.3, pitch = { 1.1, 1.1 }, stopAfter = 1.5 }, -- the counter bell, one light ring
	announceUpdate = { id = 77566342592571, volume = 0.3, pitch = { 1.05, 1.05 } }, -- a magic shimmer: something new
	announceEvent = { id = 1839901334, volume = 0.3, stopAfter = 2.5 }, -- the event horn, softer and shorter
	announceCelebrate = { id = 9120749869, volume = 0.3, stopAfter = 3 }, -- Pro Sound Effects "Wind Chimes 1": happy glass bells
	notifyGood = { id = 9120217544, volume = 0.3, pitch = { 1.3, 1.35 } }, -- a small bright chime
	notifyProblem = { id = 9125654847, volume = 0.4, pitch = { 0.75, 0.8 } }, -- a soft low tick, never scary
	notifyImportant = { id = 9125485591, volume = 0.45, stopAfter = 1.5 }, -- the counter bell: look at me
	notifyDanger = { id = 9118113271, volume = 0.5, pitch = { 1.25, 1.3 }, stopAfter = 1 }, -- one short alarm blip
	notifyEpic = { id = 77566342592571, volume = 0.45, pitch = { 1.15, 1.2 } }, -- shimmer, two notes
	notifyTick = { id = 9113591001, volume = 0.35, pitch = { 1.6, 1.7 } }, -- last orders countdown tick
	plateLegendary = { id = 1838583668, volume = 0.6, pitch = { 1.05, 1.1 }, stopAfter = 2.5 }, -- a short fanfare
	plateMythic = { id = 9114054266, volume = 0.8, pitch = { 0.6, 0.65 } }, -- a deep boom
	plateRelic = { id = 9120217544, volume = 0.6, pitch = { 0.55, 0.6 } }, -- a low, old ring
	plateSecret = { id = 77566342592571, volume = 0.55, pitch = { 0.8, 0.85 } }, -- a slow shimmer (the cinematic follows)
	plateCritic = { id = 1838583668, volume = 0.5, pitch = { 1.2, 1.25 }, stopAfter = 2 }, -- a trumpet sting
	criticArrive = { id = 9125935023, volume = 0.6, pitch = { 0.9, 0.95 } }, -- the shop door chime: he walks in
}

-- ===== Shop Music Box + Custom Doorbell passes (Sean, Ace OK 2026-12-05; docs/11 §4.5) =====
-- The owner picks one (data shopSounds.music / .doorbell, RequestSetShopSound); everyone inside that shop hears it
-- (Player attributes DF_ShopMusic / DF_ShopBell, SoundController). "" = the normal shop playlist / the classic bell.
-- Picked from Roblox-licensed libraries (APM, DistroKid, Pro Sound Effects) by title. Listen once in Play and swap ids freely.
Sounds.MUSIC_BOX = {
	{ id = "Swing", name = "Swing Parlor", tracks = {
		{ id = 1842120104, name = "The High Hat Swing Club" },
		{ id = 1836570946, name = "Late Night With Ray" },
	} },
	{ id = "Cafe", name = "Cafe Strings", tracks = {
		{ id = 75448176032681, name = "Cafe Serenade" },
		{ id = 138376823086129, name = "Moonlit Cafe" },
		{ id = 72541940905399, name = "Eternal Cafe Nights" },
	} },
	{ id = "Guitar", name = "Window Guitar", tracks = {
		{ id = 121258493858244, name = "Quiet Guitar Near the Window" },
		{ id = 83546335370083, name = "Soft Guitar in the Morning Light" },
		{ id = 122624027580555, name = "Background Guitar for Reading Time" },
	} },
	{ id = "Lofi", name = "Lo-fi Corner", tracks = {
		{ id = 89402602954424, name = "Pastel Corner Life" },
		{ id = 136228570470406, name = "Apartment Windows with Modern Chill Jazz" },
		{ id = 140722099430139, name = "Morning" },
	} },
	{ id = "Lullaby", name = "Music Box Lullaby", tracks = {
		{ id = 9047785119, name = "Music Box Lullaby" },
	} },
}
Sounds.DOORBELLS = {
	{ id = "Counter", name = "Counter Bell", sound = 9125485591, volume = 0.5, stopAfter = 2.5 },
	{ id = "Cuckoo", name = "Cuckoo Clock", sound = 9114016549, volume = 0.6 },
	{ id = "Bicycle", name = "Bicycle Bell", sound = 9125390321, volume = 0.5, stopAfter = 2.5 },
	{ id = "Wind", name = "Wind Chimes", sound = 9119447936, volume = 0.45, stopAfter = 3 },
	{ id = "Sparkle", name = "Sparkle", sound = 9116394545, volume = 0.5 },
	{ id = "Notes", name = "Music Box Notes", sound = 9117040377, volume = 0.5, stopAfter = 3 },
}
-- Ride passes (RideController, 2026-12-05): a 3D loop on each rider, louder and higher with speed, through the sfx group.
-- start = seconds to skip at the top of the clip (the library takes begin with a push-off). Pro Sound Effects library.
-- One-shots (jump = takeoff, land = touchdown, mount / dismount = stepping on / off) play on the rider for everyone nearby:
-- { id, volume, pitch, start (seconds into the clip), length (cut after this many seconds, with a short fade) }. The start /
-- length cuts were measured from each clip's loudness so only the "pop" / "clack" part plays.
-- layer = a second loop under the first (the hoverboard's deep hum). idle = loudness while standing still (0..1 of volume).
local whoosh = 9114340693 -- sci-fi tonal whoosh (energy pass-by)
Sounds.RIDES = {
	Board = { id = 9125955982, volume = 0.5, pitch = { 0.85, 1.15 }, start = 3, -- skateboard: constant rolling, wheels close up
		jump = { id = 9125958103, volume = 0.7, pitch = 1, start = 0, length = 0.2 }, -- tail snap (ollie pop)
		land = { id = 9125952522, volume = 0.6, pitch = 1, start = 0.3, length = 0.6 }, -- board slaps down on the wheels
	},
	Skates = { id = 9118704317, volume = 0.45, pitch = { 0.9, 1.15 }, start = 1, -- roller skating: strides and gliding
		jump = { id = 9118702365, volume = 0.5, pitch = 1.1, start = 0, length = 0.14 }, -- skates leave the floor
		land = { id = 9118700729, volume = 0.65, pitch = 1, start = 0, length = 0.7 }, -- wheels clatter back down
	},
	-- 2026-12-05: Sean couldn't hear the hoverboard: everything about 2.5x louder (the sfx group is at 0.6 on top of this),
	-- the hum pitched less high so it has body, and it stays near full volume while standing still
	Hover = { id = 9125566994, volume = 1.2, pitch = { 1.05, 1.4 }, start = 0, idle = 0.75, -- sci-fi force field hum
		layer = { id = 9125674129, volume = 1, pitch = { 0.95, 1.2 }, idle = 0.85 }, -- deep bassy hum under it
		jump = { id = whoosh, volume = 1.1, pitch = 1.15, start = 0.35, length = 1 }, -- boost whoosh
		land = { id = whoosh, volume = 0.9, pitch = 0.6, start = 0.4, length = 0.45 }, -- soft low "whomp"
		mount = { id = whoosh, volume = 1.1, pitch = 1.35, start = 0.35, length = 0.8 }, -- powers up
		dismount = { id = whoosh, volume = 1, pitch = 0.7, start = 0.35, length = 0.7 }, -- powers down
	},
}
-- each choice becomes a normal playlist ("box_<id>") and a normal 3D effect ("bell_<id>"), so SoundController plays them like any other
for _, station in Sounds.MUSIC_BOX do
	Sounds.MUSIC["box_" .. station.id] = station.tracks
end
for _, bell in Sounds.DOORBELLS do
	Sounds.SFX["bell_" .. bell.id] = { id = bell.sound, volume = bell.volume, rolloff = 60, stopAfter = bell.stopAfter }
end
function Sounds.findChoice(list: { any }, id: any): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- The end-of-box reveal cutscene (Client/RevealCutscene, 2026-12-04): played by the cutscene itself (it needs to stop / fade the
-- drone and the heartbeat), through the SFX SoundGroup so the Settings "sfx" switch still mutes them. looped = a bed that the
-- cutscene fades out. APM library ids + Daily Sounds (free synthesized SFX); all checked to load in this place on 2026-12-04.
-- stepMythic is a user upload (a choir swell): if it is silent in the live game, swap it for another choir here.
Sounds.CUTSCENE = {
	drone = { id = 1837081529, volume = 0.5, looped = true }, -- APM "Impending Vortex": the low tension bed under the climb
	riser = { id = 94077390731779, volume = 0.6, start = 1.6 }, -- Daily Sounds "Cinematic Riser" (3.1 s): the dive into the crate; peaks 2.5 s in, so start late enough that the peak lands on the flash
	whoosh = { id = 137081214744553, volume = 0.55, pitch = { 0.8, 0.9 }, start = 0.22 }, -- camera moves (start skips its quiet lead-in)
	whooshOut = { id = 127183292018512, volume = 0.45, pitch = { 0.85, 0.95 } }, -- out of the white flash
	lightOn = { id = 9113591001, volume = 0.55, pitch = { 0.32, 0.36 } }, -- a deep "thunk" as a pedestal spotlight switches on
	crack = { id = 9113591001, volume = 0.95, pitch = { 0.42, 0.48 } }, -- the case cracks one step higher
	stepLegendary = { id = 77566342592571, volume = 0.6, pitch = { 1.15, 1.2 } }, -- gold shimmer
	stepRelic = { id = 87058958593472, volume = 0.5, stopAfter = 3.5 }, -- Daily Sounds "Church Bell Toll": an ancient bell
	stepMythic = { id = 140582315238747, volume = 0.6, stopAfter = 4.5, start = 1.0 }, -- a mystical choir swell (silent for its first 1.2 s)
	heartbeat = { id = 132163421525060, volume = 0.9 }, -- Daily Sounds "Fast Heartbeat": the black-out before a Secret
	glitch = { id = 140043289814504, volume = 0.7 }, -- white-noise glitch
	glitch2 = { id = 139270878688020, volume = 0.55 },
	impact = { id = 119977062667102, volume = 0.85, start = 0.5 }, -- the reveal hit (the hit is 0.62 s in; start just before it)
	slam = { id = 1843023670, volume = 0.65, stopAfter = 4 }, -- APM "Rumble Slam": under a Mythic / Secret reveal
	boom = { id = 1843025832, volume = 0.6, stopAfter = 5 }, -- APM "Bikini Boom": a Secret's extra low boom
	sparkle = { id = 9120217544, volume = 0.6, pitch = { 0.95, 1.0 } }, -- the item turns in the light
	note = { id = 9117040377, volume = 0.55, pitch = { 0.5, 0.5 }, stopAfter = 2.2 }, -- one low music-box note: a Secret's colour floods back (docs/39 stage 7)
}

-- Work loops while a restoration minigame is making progress (start on progress, fade out ~0.25 s after it stops).
Sounds.WORK = {
	Wipe = { id = 9113597285, volume = 0.5 },
	Scrape = { id = 9116822056, volume = 0.45 },
	Polish = { id = 9118740884, volume = 0.4 },
}

-- Secret skin sounds (Client/SecretFx; Sean 2026-12-06). Played from the NEAREST lit piece only (one loop for a whole shop,
-- not one per piece), through the sfx group, so the "Sound effects" switch mutes them. Checked to load 2026-12-06.
Sounds.SECRET = {
	kitsune = {
		loop = { id = 84505057446001, volume = 0.35, speed = 1.1 }, -- DistroKid "Knisterndes Lagerfeuer": a soft crackling fox fire
		flare = { id = 9120749869, volume = 0.45, stopAfter = 3 }, -- Pro Sound Effects "Wind Chimes 1": glass furin bells as the tails flare
		range = 45, -- studs: heard inside the shop, silent from the street
	},
}

return Sounds
