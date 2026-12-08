-- Titles.luau (ReplicatedStorage.Shared.Config.Titles)
-- Purpose: the Restorer titles you unlock by level, the special titles, and the milestone boxes (Sean, Ace OK 2026-11-29;
-- docs/02_Economy.md §7b). The player picks which unlocked title to wear in the Titles window (saved as `titleChoice`;
-- "" = Auto: the newest one). Milestone boxes are claimed in the same window once the delivery spot has room
-- (saved as `milestonesClaimed`). Config is data: rename titles or change rewards here, never in code.
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by Shared/Titles, ProgressionService, TitlesController, tests.

local Titles = {}

-- Level titles, lowest first. id = what is saved in titleChoice (never rename an id: saves point at it).
Titles.Level = {
	{ id = "Novice", level = 1, text = "Novice Cleaner" },
	{ id = "Apprentice", level = 5, text = "Apprentice" },
	{ id = "Tinkerer", level = 10, text = "Tinkerer" },
	{ id = "Restorer", level = 15, text = "Restorer" },
	{ id = "Journeyman", level = 20, text = "Journeyman" },
	{ id = "Craftsman", level = 25, text = "Craftsman" },
	{ id = "Expert", level = 30, text = "Expert Restorer" },
	{ id = "Master", level = 35, text = "Master Restorer" },
	{ id = "GrandCurator", level = 40, text = "Grand Curator" },
	{ id = "LegendaryCurator", level = 45, text = "Legendary Curator" },
	{ id = "LivingLegend", level = 50, text = "Living Legend" },
}

-- Special titles you earn another way. `attribute` = the Player attribute that unlocks it (set by its own service).
-- The ORDER is the Auto order: Auto wears the first special title you own, else your newest level title.
-- Sean 2026-11-29: one title at a time. Founder, One of One and VIP used to show on top of the chosen title; now they are titles
-- you wear like any other (only the worn one shows, above the head and in the player list). `hidden` = not listed in the Titles
-- window until owned (nobody can work towards them there). `display` = the exact text shown (else icon + text).
-- `style` = the look FlairController / PlayerListController give it.
-- Admin-given titles (Sean 2026-12-08): an admin can give any title to a player (/title, the admin panel's Give tab); it is saved
-- in `titlesGiven` and counts as owned. `locked` = can never be given: it belongs to one account only. No `attribute` = only an
-- admin can give it (Content Creator).
Titles.Special = {
	-- Founder (Sean 2026-12-08): ONLY Titles.FounderUserId wears it (GroupRewardService), whatever anyone's group role is
	{ id = "Founder", text = "Founder", icon = "👑", attribute = "DF_Founder", hidden = true, style = "Founder", locked = true },
	{ id = "OneOfOne", text = "The Architect", display = "THE ARCHITECT", attribute = "DF_OneOfOne", hidden = true, style = "OneOfOne", locked = true }, -- MonetizationService
	-- 2026-12-04: THE ARCHITECT is Ace's alone (Titles.ArchitectUserId); the other devs in Config/Admins wear Lead Developer
	-- (a clean steel plaque with a gear, no aura, no join intro)
	{ id = "Developer", text = "Lead Developer", display = "LEAD DEVELOPER", attribute = "DF_Developer", hidden = true, style = "Developer", locked = true }, -- MonetizationService
	-- Content Creator (Sean 2026-12-08): for YouTubers / streamers who make videos of the game. Admin-given only (no attribute).
	{ id = "ContentCreator", text = "Content Creator", display = "CONTENT CREATOR", hidden = true, style = "ContentCreator" },
	{ id = "VIP", text = "VIP", icon = "★", attribute = "DF_VIP", hidden = true, style = "VIP" }, -- the VIP pass; a VIP's own title text replaces "VIP"
	{ id = "Insider", text = "Shop Insider", icon = "🏷️", attribute = "DF_Insider", style = "Insider" }, -- community group (GroupRewardService)
}

-- The one player who is The Architect (Ace). Other ids in Config/Admins get Lead Developer.
Titles.ArchitectUserId = 2515374038
-- The one player who is the Founder (Sean, iizxeroo, 2026-12-08). Nobody else can wear or be given it.
Titles.FounderUserId = 852433571

-- Milestone boxes: [level] = { crate, capsule? }. capsule = a Time Capsule inside (2 bonus Rare / Epic / Legendary items).
Titles.Milestones = {
	[20] = { crate = "FleaMarket" },
	[25] = { crate = "AntiqueDealer" },
	[30] = { crate = "AntiqueDealer" },
	[35] = { crate = "EstateSale" },
	[40] = { crate = "EstateSale" },
	[45] = { crate = "EstateSale" },
	[50] = { crate = "EstateSale", capsule = true },
}

return Titles
