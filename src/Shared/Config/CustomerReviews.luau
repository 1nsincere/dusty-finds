-- CustomerReviews.luau
-- Purpose: terminal review copy and in-session presentation settings.
-- Owner: Dev 3 (Sean). Depends on customer types and removal reasons.

return {
	DisplaySeconds = 2.5,
	HistoryLimit = 10,
	PaidTones = { Delighted = "praise", Happy = "praise", Upset = "neutral", Angry = "complaint" },
	Outcomes = {
		paid = { tone = "neutral", defaultMood = "Neutral", default = { "Salamat sa item!" }, moods = {
			Delighted = { "Ang bilis! Salamat!" }, Happy = { "Ayos! Salamat!" },
			Upset = { "Okay na. Salamat." }, Angry = { "Sana mas maayos next time." },
		} },
		haggled = { tone = "complaint", defaultMood = "Budget", default = { "Hindi pasok sa budget ko. Salamat pa rin!" } },
		impatient = { tone = "complaint", defaultMood = "Irritated", default = { "Medyo matagal. Balik ako!" } },
		pathBlocked = { tone = "neutral", defaultMood = "Blocked", default = { "Dadaan na lang ako ulit." } },
	},
	ByType = {
		Kid = { paid = { Happy = { "Ang saya! Salamat!" } }, impatient = { default = { "Medyo matagal. Balik ako!" } } },
		Grandpa = { paid = { Happy = { "Ayos ang serbisyo. Salamat!" } }, impatient = { default = { "Balik na lang ako mamaya." } } },
		Collector = { paid = { Delighted = { "Sulit ang nakita ko. Salamat!" } }, haggled = { default = { "Pag-iisipan ko muna." } } },
		Teen = { paid = { Happy = { "Nice find! Salamat!" } }, impatient = { default = { "Medyo mahaba ang wait. Balik ako!" } } },
	},
}
