-- Cast.luau (ReplicatedStorage.Shared.Config.Cast)
-- Purpose: the named neighbours of the canal town (docs/21 "Bayan Life" section 3.1). The SAME people show up in the park
-- (ParkLifeController), knock on shop doors as carolers (DoorVisitorService), and later shop in your store, so the town is one
-- connected cast instead of strangers. DATA only: names, looks, friends, lines. Add a person = add a row.
-- Owner: Dev 2 (Dwayne) for behaviour / lines, Dev 1 (Ace) for anything that touches money. Depends on: nothing.
-- Read by: ParkLifeController (client), DoorVisitorService (server), tests (CastCheck).
--
-- look: a model in ReplicatedStorage.Assets.Townsfolk (Kid, Teen, Student, Shopper, Jogger, Vendor, Collector, Grandpa).
--   skin / shirt / pants tint the look so every cast member is a different person without new assets (Clothing.Color3 tints).
--   hairFrom: borrow the hair accessory of another look ("" = keep). Outfits per season come later (docs/21 3.5).
-- lines: {friend} = a friend's name, {name} = their own name. Keep them short (bubbles are 150 px) and kid-safe.
--   Write them how people here really talk (Taglish): teens use Gen Z slang (et = te/sis, paldo, sana all, awit, omsim,
--   charot, lods, G), titas ask "kailan ka mag-aasawa?", lolas say "kumain ka na ba?". No textbook English (team ask 2026-12-08).

export type Person = {
	id: string,
	name: string,
	role: string,
	look: string,
	skin: Color3,
	shirt: Color3?,
	pants: Color3?,
	hairFrom: string?,
	scale: number?, -- 0.8 for kids
	walk: number, -- studs per second
	customerType: string, -- Config.Customers type they shop as (Kid / Teen / Grandpa / Collector)
	friends: { string },
	likes: { string }, -- park activities they pick most: sit, chat, buy, play, photo, read
	lines: { [string]: { string } },
	foreigner: boolean?, -- a visitor (not a neighbour): kept out of the normal rotation, gets ParkLife.Convos when chatting
}

local SKIN = {
	light = Color3.fromRGB(241, 205, 170),
	tan = Color3.fromRGB(214, 162, 118),
	brown = Color3.fromRGB(176, 120, 82),
	deep = Color3.fromRGB(128, 84, 58),
}

local Cast: { [string]: Person } = {
	MangRamon = {
		id = "MangRamon", name = "Mang Ramon", role = "fishball vendor", look = "Vendor", skin = SKIN.brown,
		shirt = Color3.fromRGB(255, 236, 200), hairFrom = "Grandpa", walk = 8, customerType = "Grandpa",
		friends = { "LolaNena", "KuyaJun", "TanodBerto" }, likes = { "chat", "sit", "buy" },
		lines = {
			chat = { "Fishball, kikiam, squid ball!", "{friend}, kumain ka na ba?", "Lakas ng benta, paldo tayo!" },
			sit = { "Hay, sakit ng likod ko.", "Upo muna, pre." },
			buy = { "Isang bibingka nga, suki!", "Pasalubong kay misis." },
			greet = { "Uy, suki! Musta?" },
		},
	},
	LolaNena = {
		id = "LolaNena", name = "Lola Nena", role = "lola who loves antiques", look = "Grandpa", skin = SKIN.tan,
		shirt = Color3.fromRGB(230, 170, 200), pants = Color3.fromRGB(120, 90, 140), hairFrom = "", walk = 6, customerType = "Grandpa",
		friends = { "MangRamon", "MaamCora", "Bunso" }, likes = { "sit", "chat", "photo" },
		lines = {
			chat = { "Noong araw, kandila lang parol namin.", "Ay naku {friend}, ang payat mo!", "Kumain ka na ba, iho?" },
			sit = { "Ang lamig ng simoy, sarap.", "Ang kukulit ng mga bata, hay." },
			photo = { "Teka, nasaan salamin ko?", "Ngiti ka, {friend}!" },
			buy = { "Isang tsokolate, anak." },
			greet = { "Ay, ang laki mo na!" },
		},
	},
	AteJoy = {
		id = "AteJoy", name = "Ate Joy", role = "Panaderia baker", look = "Shopper", skin = SKIN.light,
		shirt = Color3.fromRGB(255, 210, 160), hairFrom = "Student", walk = 9, customerType = "Teen",
		friends = { "TitaBaby", "Jessa", "KapLuz" }, likes = { "buy", "chat", "read" },
		lines = {
			chat = { "Sold out pandesal ko, paldo!", "{friend}, tikman mo 'tong ensaymada.", "Puyat ako sa bake, et." },
			buy = { "Dalawang puto bumbong po!", "Pang-Noche Buena, ganern." },
			read = { "Luh, sino nag-Critic's Choice?", "Tara, donate tayo sa drive!" },
			greet = { "Uy! Bagong luto 'yung pandesal!" },
		},
	},
	KuyaJun = {
		id = "KuyaJun", name = "Kuya Jun", role = "jeepney driver", look = "Jogger", skin = SKIN.deep,
		shirt = Color3.fromRGB(90, 140, 210), hairFrom = "", walk = 10, customerType = "Teen",
		friends = { "MangRamon", "Paolo", "TanodBerto" }, likes = { "chat", "buy", "sit" },
		lines = {
			chat = { "Barya lang po sa umaga.", "{friend}, sakay ka mamaya?", "Grabe traffic sa plaza, awit." },
			buy = { "Tsokolate, 'yung mainit ha." },
			sit = { "Break muna sa byahe, pre." },
			greet = { "Kanto! Kanto lang!" },
		},
	},
	TanodBerto = {
		id = "TanodBerto", name = "Tanod Berto", role = "barangay tanod (runs the Tanod post)", look = "Collector", skin = SKIN.brown,
		shirt = Color3.fromRGB(70, 90, 60), pants = Color3.fromRGB(50, 50, 55), hairFrom = "Jogger", walk = 9, customerType = "Collector",
		friends = { "KapLuz", "KuyaJun", "MangRamon" }, likes = { "read", "chat", "sit" },
		lines = {
			chat = { "Hoy, bawal tumambay... joke lang.", "{friend}, ingat pauwi ha.", "I-lock niyo shop niyo mamaya!" },
			read = { "May balita ba sa magnanakaw?", "Ayos, napalayas niyo siya!" },
			sit = { "Bantay mode lang." },
			greet = { "Ligtas ang bayan!" },
		},
	},
	Bunso = {
		id = "Bunso", name = "Bunso", role = "kid caroler", look = "Kid", skin = SKIN.tan,
		shirt = Color3.fromRGB(230, 80, 80), hairFrom = "", scale = 0.85, walk = 12, customerType = "Kid",
		friends = { "Totoy", "LolaNena" }, likes = { "play", "photo", "buy" },
		lines = {
			play = { "Taya ka!", "Bleh, 'di mo ako mahuli!", "Time first, time first!" },
			photo = { "Wacky naman!", "Sa puno tayo!" },
			buy = { "Bibingka po, isa!" },
			carol = { "Sa may bahay, ang aming bati!", "Merry Christmas na maluwalhati!" },
			greet = { "Pamasko po, Ninang!" },
		},
	},
	Totoy = {
		id = "Totoy", name = "Totoy", role = "kid caroler", look = "Kid", skin = SKIN.brown,
		shirt = Color3.fromRGB(80, 160, 100), pants = Color3.fromRGB(60, 70, 120), hairFrom = "Student", scale = 0.85, walk = 12,
		customerType = "Kid", friends = { "Bunso", "Jessa" }, likes = { "play", "buy", "photo" },
		lines = {
			play = { "Ako na naman taya, ang daya!", "Teka lang, hingal na ako!", "Bilis, bilis!" },
			buy = { "Tsokolate po, 'yung marami!" },
			photo = { "Peace sign!" },
			carol = { "Ang pasko ay sumapit!", "Tayo ay mangagsiawit!" },
			greet = { "Ninong, pamasko po!" },
		},
	},
	MaamCora = {
		id = "MaamCora", name = "Ma'am Cora", role = "teacher and collector", look = "Collector", skin = SKIN.light,
		shirt = Color3.fromRGB(200, 120, 160), pants = Color3.fromRGB(70, 60, 80), hairFrom = "Shopper", walk = 8, customerType = "Collector",
		friends = { "LolaNena", "Paolo", "Jessa" }, likes = { "read", "chat", "photo" },
		lines = {
			chat = { "Field trip namin sa museum!", "{friend}, tapos mo na 'yung libro?", "Ang daming rare finds ngayon." },
			read = { "Teka, check ko ang Chismis Board.", "Sino'ng naka-Mythic?!" },
			photo = { "Pang-bulletin board 'to!" },
			greet = { "Good morning, class! Ay, sorry." },
		},
	},
	TitaBaby = {
		id = "TitaBaby", name = "Tita Baby", role = "fashionable tita", look = "Shopper", skin = SKIN.tan,
		shirt = Color3.fromRGB(240, 120, 90), pants = Color3.fromRGB(240, 230, 210), hairFrom = "", walk = 7, customerType = "Teen",
		friends = { "AteJoy", "LolaNena", "KapLuz" }, likes = { "photo", "chat", "buy" },
		lines = {
			photo = { "Sa good side ko, ha!", "Isa pa! Pumikit ako dun." },
			chat = { "{friend}, kailan ka mag-aasawa?", "Ang ganda ng shop na 'yon, bet ko!" },
			buy = { "Puto bumbong, extra niyog!" },
			greet = { "Hi, darling! Tumaba ka, ha." },
		},
	},
	Jessa = {
		id = "Jessa", name = "Jessa", role = "student", look = "Teen", skin = SKIN.brown,
		shirt = Color3.fromRGB(150, 110, 220), hairFrom = "Shopper", walk = 10, customerType = "Teen",
		friends = { "Paolo", "AteJoy", "Totoy" }, likes = { "chat", "photo", "sit" },
		lines = {
			chat = { "Tapos na exams, laya na, et!", "{friend}, mall tayo? G?", "Sana all may jowa ngayong Pasko." },
			photo = { "Pang-story, wait lang.", "Ang ganda ng lighting, et!" },
			sit = { "Hinihintay ko pa barkada ko...", "Scroll lang, 'wag niyo ako." },
			greet = { "Hiii, et!" },
		},
	},
	Paolo = {
		id = "Paolo", name = "Paolo", role = "student", look = "Student", skin = SKIN.tan,
		shirt = Color3.fromRGB(240, 200, 80), hairFrom = "", walk = 11, customerType = "Teen",
		friends = { "Jessa", "KuyaJun", "MaamCora" }, likes = { "chat", "read", "buy" },
		lines = {
			chat = { "{friend}, ball tayo mamaya?", "Ipon muna para sa crate, awit.", "Omsim, ang angas ng restore ko!" },
			read = { "Sheesh, may naka-Secret?!" },
			buy = { "Dalawang bibingka, lods!" },
			greet = { "Lods! Ano'ng ganap?" },
		},
	},
	KapLuz = {
		id = "KapLuz", name = "Kap Luz", role = "barangay captain (runs the Bayanihan Drive)", look = "Shopper", skin = SKIN.deep,
		shirt = Color3.fromRGB(250, 250, 245), pants = Color3.fromRGB(40, 60, 110), hairFrom = "Grandpa", walk = 7, customerType = "Collector",
		friends = { "TanodBerto", "AteJoy", "TitaBaby" }, likes = { "read", "chat", "sit" },
		lines = {
			chat = { "Salamat sa donasyon, mga kabarangay!", "{friend}, malapit na Noche Buena!", "Bayanihan tayo, ha!" },
			read = { "Lumalaki na ang gift pile!", "Salamat, mga suki!" },
			sit = { "Ang saya ng plaza ngayon." },
			greet = { "Maligayang Pasko, bayan!" },
		},
	},
	-- Italian visitors (the canal town reminds them of home). They talk like foreign vloggers in the Philippines: Italian + English
	-- + proud bits of Tagalog; the Pinoys answer in nervous English ("nosebleed!"). Their two-way chats are ParkLife.Convos.
	Marco = {
		id = "Marco", name = "Marco", role = "Italian travel vlogger", look = "Jogger", skin = SKIN.light,
		shirt = Color3.fromRGB(240, 240, 250), pants = Color3.fromRGB(60, 80, 130), hairFrom = "Student", walk = 9, customerType = "Collector",
		friends = { "Giulia", "Paolo", "Jessa" }, likes = { "chat", "buy", "photo" }, foreigner = true,
		lines = {
			chat = { "Ciao ragazzi, welcome back!", "Like and subscribe, mga kaibigan!", "Today I try the taho. Wish me luck!" },
			sit = { "Bellissimo, this park.", "Editing the vlog, momento." },
			buy = { "One taho, per favore! Isa po!", "How much... magkano po?" },
			eat = { "Mamma mia, ang sarap!", "Sweet spaghetti?! Incredibile!" },
			photo = { "Thumbnail! Make the shock face!" },
			read = { "Chismis? What is chismis?" },
			greet = { "Ciao, kabayan!" },
		},
	},
	Giulia = {
		id = "Giulia", name = "Giulia", role = "Italian exchange student", look = "Shopper", skin = SKIN.light,
		shirt = Color3.fromRGB(120, 180, 140), pants = Color3.fromRGB(240, 230, 215), hairFrom = "Teen", walk = 9, customerType = "Teen",
		friends = { "Marco", "Jessa", "MaamCora" }, likes = { "chat", "sit", "buy" }, foreigner = true,
		lines = {
			chat = { "{friend}, teach me more Tagalog!", "Salamat po! I said it right?", "Everyone says 'po', so cute!" },
			sit = { "Che bello... ang ganda!", "I miss my nonna, but here is nice." },
			buy = { "Halo-halo, per favore!", "Isa po! Grazie... salamat!" },
			eat = { "Grazie! Busog na ako!", "Balut? No, no, grazie!" },
			photo = { "For my nonna in Italy!" },
			read = { "Mythic? What is Mythic, scusa?" },
			greet = { "Ciao! Kumusta po?" },
		},
	},
}

-- the stable order every client uses (scenes pick people by index, so it must be the same everywhere).
-- Marco + Giulia are last: ParkLifeController places visitors itself (ParkLife.Visitors), never in the normal rotation.
local ORDER = { "MangRamon", "LolaNena", "AteJoy", "KuyaJun", "TanodBerto", "Bunso", "Totoy", "MaamCora", "TitaBaby", "Jessa", "Paolo", "KapLuz",
	"Marco", "Giulia" }

return {
	People = Cast,
	Order = ORDER,
}
