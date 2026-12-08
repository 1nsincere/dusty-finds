-- Announce.luau (ReplicatedStorage.Shared.Config.Announce)
-- Purpose: dev announcements (Sean 2026-12-06): the admin panel's Announce tab sends a message to every server; every player
-- sees a big banner with the sender's avatar face, name and title. Styles, titles and limits live here, not in code.
-- WHO may send: only the user ids in Config/Admins (AnnounceService checks on the server).
-- Owner: Dev 3 (Sean). Depends on: nothing. Read by AnnounceService (server), DevAnnouncementController + AdminPanelController (client).

local Announce = {}

-- The banner's look per style: icon, the tag text, the accent colour, and its own sound (a Config/Sounds SFX key; Sean
-- 2026-12-09: a different, quieter sound per kind of announcement, all from sounds the game already uses).
Announce.Styles = {
	Info = { icon = "📢", label = "ANNOUNCEMENT", color = Color3.fromRGB(77, 163, 255), sound = "announceInfo" },
	Update = { icon = "🛠️", label = "NEW UPDATE", color = Color3.fromRGB(46, 204, 160), sound = "announceUpdate" },
	Event = { icon = "🎉", label = "EVENT", color = Color3.fromRGB(255, 122, 77), sound = "announceEvent" },
	Celebrate = { icon = "🏆", label = "CELEBRATION", color = Color3.fromRGB(255, 200, 58), sound = "announceCelebrate" },
}
Announce.StyleOrder = { "Info", "Update", "Event", "Celebrate" }

-- The badge under the sender's name. Anyone in Config/Admins who is not listed here gets DefaultTitle.
Announce.Titles = {
	[852433571] = "OWNER", -- iizxeroo (Sean, 2026-12-06: Sean = OWNER; Ace and Dwayne = DEVELOPER, the default)
}
Announce.DefaultTitle = "DEVELOPER"

Announce.MaxLength = 200 -- characters
Announce.CooldownSeconds = 30 -- per admin, between two announcements
Announce.ShowSeconds = 10 -- how long the banner stays (+ a little more for long messages)
Announce.Topic = "DF_DevAnnounce" -- the MessagingService topic (every server listens to it)

return Announce
