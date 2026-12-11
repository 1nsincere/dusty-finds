-- ParkLife.luau (ReplicatedStorage.Shared.Config.ParkLife)
-- Purpose: what the cast does in the Bayan park (docs/21 section 3.2). Timings, how many people per activity, and the lines for
-- people who are not in the cast ("extras"). The places come from the map itself (BayanPark benches, kiosks, board, arches),
-- so moving a bench in Studio moves its sitter. DATA only. Read by ParkLifeController (client, cosmetic, no server work).
-- Owner: Dev 2 (Dwayne). Depends on: Config.Cast.
--
-- How a "beat" works: every BeatSeconds the park re-casts. In each beat a slot's person walks in from the nearest bridge arch
-- (a staggered start so they don't all arrive together), does the activity, and walks back out before the beat ends. Who goes
-- where comes from the server clock only, so every player sees the same people doing the same things.

return {
	BeatSeconds = 80,
	Stagger = 12, -- seconds: arrivals / departures spread over this window inside the beat
	EmptyChance = 0.2, -- a slot sometimes stays empty for a beat (the park breathes)
	ActiveWithin = 230, -- studs from the park centre: farther than this, nothing is built or updated
	AnimateWithin = 120, -- studs: closer than this, bodies animate every frame
	BubbleRange = 45, -- studs: speech bubbles + name tags only this close
	BubbleEvery = 9, -- seconds between lines for one person
	BubbleFor = 4, -- seconds a line stays up

	-- slot counts (full / phones + Reduce effects)
	Benches = { "Bench1", "Bench3", "Bench5", "Bench7" }, -- every other bench stays free for players
	BenchesReduced = { "Bench1", "Bench5" },
	-- the upper plaza round the park (2026-12-08): one buyer per food cart, diners at the karinderya tables
	-- (Workspace.CanalTownAssembly.FoodCarts + PlazaLife.Karinderya). They walk in along the ring path (radius PlazaRingR).
	PlazaRingR = 56,
	CartBuyers = { "FishballCart", "TahoCart", "HaloHaloCart", "BananaCueCart", "BarbecueCart", "PandesalCart" },
	CartBuyersReduced = { "FishballCart", "BarbecueCart", "HaloHaloCart" },
	EatSeats = 6, -- EatSeat1..6 (reduced: every other one)
	ChatSpots = { -- (angle in degrees round the tree, radius): two friends stand here facing each other
		{ deg = 67.5, r = 16 }, { deg = 157.5, r = 16 }, { deg = 337.5, r = 16 },
	},
	ChatSpotsReduced = 1,
	PlayRadius = 16.5, -- the kids' tag loop round the planter
	PlaySpeed = 11,
	PhotoDeg = 270, -- poser stands at PhotoR, the friend taking the photo at PhotoR + 4.5, both on this side of the tree
	PhotoR = 16,
	-- fixed staff: who runs each kiosk (Kiosk_<Stall> in the map). A cast id or an extra's display name.
	KioskStaff = { Bibingka = "Aling Remy", PutoTsokolate = "Mang Tonyo", Pamasko = "KapLuz" },
	-- the kids who play tag (also the carolers: while Workspace attribute CarolersOut is set, extras play instead)
	Kids = { "Bunso", "Totoy" },

	Activities = { "sit", "chat", "buy", "photo", "read" }, -- the rotating cast fills these (kids + staff are fixed)

	-- lines for extras and for cast members who have no line for that activity
	Lines = {
		-- how people here really talk (Taglish + Gen Z: et = te/sis, paldo, awit, omsim, charot). No textbook English.
		sit = { "Tambay muna tayo.", "Sweater weather, sarap.", "Pahinga muna, et." },
		chat = { "Ano'ng ganap, et?", "Ubos na 13th month ko, awit.", "Paldo ka ngayon ah!", "Omsim!", "Sana all, charot!",
			"May foreigner sa plaza, et!", "Nosebleed ako kanina, grabe." },
		buy = { "Kuya, isa nga po!", "Magkano po 'to?", "Pa-extra sauce, kuya!" },
		eat = { "Sheesh, ang sarap!", "Busog lusog!", "Diet? Next year na.", "Ang anghang, et!", "Isa pa nga, char." },
		photo = { "Isa pa, 'di ako ready!", "Pang-story 'to.", "Wacky naman!" },
		read = { "Luh, totoo ba 'to?", "Anyare dito?", "Grabe, ang chismis!" },
		play = { "Taya!", "Hahaha!", "Bilis!" },
		vendorCall = { "Bibingka! Mainit pa!", "Puto bumbong, suki!", "Pamasko, tara na!" },
		vendorServe = { "Heto na, suki!", "Balik ka ha!", "Ingat, mainit!" },
	},
	-- Italian visitors (Cast foreigner = true). Each beat one stands at chat spot VisitorChatSpot (side a) talking with a Pinoy,
	-- the other eats at the karinderya (eat:VisitorEatSeat). They swap every beat.
	Visitors = { "Marco", "Giulia" },
	VisitorChatSpot = 1,
	VisitorEatSeat = 1,
	-- two-way chats between a visitor (F) and a Pinoy (P), one line per bubble window, in order. The old-school
	-- "foreigner meets Pinoy" vibe: they try Tagalog, we try English. Keep each line short (bubbles are 150 px) and kid-safe.
	Convos = {
		{ { "F", "Ciao! Excuse me, the museum?" }, { "P", "Ah... straight, then... left? Nosebleed!" },
			{ "F", "Grazie! Ay, salamat po!" }, { "P", "Welcome po! Ingat... I mean, take care!" } },
		{ { "F", "How are you today?" }, { "P", "I'm fine, thank you, and you?" },
			{ "F", "Bene, bene! Very good!" }, { "P", "Okay, ubos na English ko." } },
		{ { "F", "Ciao ragazzi! Say hi to my vlog!" }, { "P", "Hello po! Hi Mama, hi Papa!" },
			{ "F", "Filipinos are so friendly!" }, { "P", "Kain ka muna? Eat first, sir!" } },
		{ { "F", "What is this? Fish... ball?" }, { "P", "Yes, yes! Very delicious, sir!" },
			{ "F", "Mamma mia! Masarap!" }, { "P", "Uy, marunong mag-Tagalog si sir!" } },
		{ { "F", "In Italy we have pasta. Here?" }, { "P", "Here, spaghetti is sweet!" },
			{ "F", "Sweet?! Mamma mia!" }, { "P", "With hotdog po! The best!" } },
		{ { "P", "Sir! Picture po tayo!" }, { "F", "Sì, of course! Cheese!" },
			{ "P", "Isa pa po! Wacky naman!" }, { "F", "Wacky? What is wacky?" } },
		{ { "F", "I love Philippines! Mabuhay!" }, { "P", "Wow! Where you from po?" },
			{ "F", "Italy! Venezia, like this canal." }, { "P", "Ah, kaya pala! Feel at home po!" } },
		{ { "P", "Do you know... uhm... the, the..." }, { "F", "Take your time, amico!" },
			{ "P", "Nevermind po, hehe." }, { "F", "Ahaha! Okay lang, okay lang!" } },
	},
	-- extras (not in the cast): their look + tint is picked from the slot and beat, no name tag
	ExtraLooks = { "Shopper", "Student", "Teen", "Jogger", "Collector", "Vendor" },
	-- Chismis Board (ChismisBoardController): filler notes when the town has little news. {name} = a cast member.
	Board = {
		ShowWithin = 120, -- studs; the board GUI only exists while the camera is this close
		MaxNotes = 4, -- 2 x 2 paper notes (bigger text reads from the benches)
		Filler = {
			"LOST: one tsinelas near the bridge. Ask {name}.",
			"{name} says the fishball sauce is extra spicy today!",
			"Choir practice tonight! Bring your tambourine.",
			"FOUND: a dusty teacup. Restore it and sell it!",
			"{name} saw a golden box by the canal. Totoo ba?",
			"Parol contest this week. Make it sparkle!",
		},
	},
}
