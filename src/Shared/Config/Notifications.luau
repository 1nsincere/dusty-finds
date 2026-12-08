-- Notifications.luau (ReplicatedStorage.Shared.Config.Notifications)
-- Purpose: what every notification looks like and how loud it is (docs/19). The server sends Remotes.Notify(kind, text)
-- and Remotes.Announcement(text, theme, details); this file turns the kind / theme into a tier (how loud), a style
-- (colour, lip, icon), a sound and the Settings switch that can mute it. Data only: change a value here to restyle.
-- Owner: Dev 1 (Ace). Read by NotificationDock, HudController, AlertController, SoundController (client only).

local Notifications = {}

-- How loud. seconds = how long a toast stays; T3 = a plate (banner), T4 = a takeover card (AlertController).
Notifications.TIERS = {
	[0] = { seconds = 3, scale = 0.86 }, -- chatter: small, no sound
	[1] = { seconds = 4, scale = 1 }, -- most things
	[2] = { seconds = 8, scale = 1.1, tapToClose = true }, -- needs a reaction: bigger, stays until tapped or 8 s
	[3] = { seconds = 5.5 }, -- a plate across the top (rarity / event)
	[4] = { seconds = 6 }, -- a takeover card (robber, Don Kritiko)
}

-- Settings switches (data `settings`, SettingsService). A kind / theme with `switch` hides when that switch is off.
-- No switch = always on (Danger, the robber and Don Kritiko must never be missed).
Notifications.SWITCHES = { rare = "notifyRare", events = "notifyEvents", chatter = "notifyChatter" }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Toast kinds (Remotes.Notify). color = medallion, lip = the strip under the card, art = UiSkin.Art icon.
-- Kinds the server already sent before 2026-12-07 (Delivery, LevelUp, Upgrade, Sale, Info, Event, Skins) keep working.
Notifications.KINDS = {
	Info = { tier = 1, color = rgb(134, 163, 181), lip = rgb(70, 101, 122), art = "Menu" },
	Quiet = { tier = 0, color = rgb(134, 163, 181), lip = rgb(70, 101, 122), art = "Menu", switch = "chatter" },
	Good = { tier = 1, color = rgb(110, 214, 120), lip = rgb(46, 140, 62), art = "Sparkles", sound = "notifyGood" },
	Problem = { tier = 1, color = rgb(255, 133, 110), lip = rgb(184, 72, 52), art = "Close", sound = "notifyProblem" },
	Warning = { tier = 2, color = rgb(255, 200, 58), lip = rgb(217, 138, 0), art = "Bell", sound = "notifyImportant" },
	Sale = { tier = 1, color = rgb(31, 194, 165), lip = rgb(11, 127, 108), art = "Cash" },
	Delivery = { tier = 1, color = rgb(255, 106, 77), lip = rgb(184, 52, 31), art = "Crate", sound = "delivery" },
	LevelUp = { tier = 2, color = rgb(255, 200, 58), lip = rgb(217, 138, 0), art = "Star", sound = "levelUp" },
	Upgrade = { tier = 1, color = rgb(61, 190, 90), lip = rgb(30, 122, 54), art = "Upgrades", sound = "purchase" },
	Event = { tier = 2, color = rgb(255, 138, 61), lip = rgb(196, 86, 24), art = "Bell", sound = "eventWarning", switch = "events" },
	Skins = { tier = 2, color = rgb(255, 107, 142), lip = rgb(191, 58, 94), art = "Sparkles", sound = "notifyImportant" }, -- wishlist skin in stock
	Visitor = { tier = 2, color = rgb(63, 167, 255), lip = rgb(31, 107, 196), art = "Visit", sound = "notifyImportant", switch = "chatter" },
	Danger = { tier = 2, color = rgb(200, 54, 47), lip = rgb(122, 24, 20), art = "Home", sound = "notifyDanger" }, -- robber progress
	Epic = { tier = 1, color = rgb(145, 104, 255), lip = rgb(90, 58, 196), art = "Sparkles", sound = "notifyEpic", shine = true, switch = "rare" },
	Rare = { tier = 1, color = rgb(63, 167, 255), lip = rgb(31, 107, 196), art = "Sparkles", sound = "notifyGood", switch = "rare" },
	-- takeovers (AlertController draws them; the dock only writes them in the history)
	Robber = { tier = 4, color = rgb(200, 54, 47), lip = rgb(122, 24, 20), art = "Home", sound = "robberAlert" },
	Critic = { tier = 4, color = rgb(122, 22, 50), lip = rgb(74, 12, 30), art = "Star", sound = "criticArrive" },
}

-- Plate themes (Remotes.Announcement's 2nd argument: a rarity, or "Critic" / "Event"). One shape for all: a plate with a
-- coloured lip and an inner border; the theme only changes the material, the tag line, one motion and the sound.
-- face / inner / edge / lip = plate, inner border, outer ring, strip under it; ink = title, tagInk = the tag + sub line.
-- motion: "glint" (one light sweep), "embers" (a few sparks rise), "dust" (a dust layer wipes off), "pearl" (a soft
-- colour band runs along the top), nil = none. rank = who goes first when several wait (the queue never drops a higher one).
Notifications.PLATES = {
	Legendary = {
		tag = "LEGENDARY", face = rgb(217, 164, 65), inner = rgb(240, 200, 102), edge = rgb(138, 95, 22), lip = rgb(122, 83, 20),
		ink = rgb(58, 37, 8), tagInk = rgb(92, 62, 12), medal = rgb(243, 205, 115), art = "Star", motion = "glint",
		-- no sound (Sean 2026-12-08): the fanfare was the same one as the Founder's arrival, so every Legendary found in the
		-- server sounded like someone spawning in. The plate still shows; Mythic and up keep their sounds.
		rank = 3, switch = "rare",
	},
	Mythic = {
		tag = "MYTHIC", face = rgb(140, 29, 44), inner = rgb(229, 180, 58), edge = rgb(74, 12, 22), lip = rgb(74, 12, 22),
		ink = rgb(255, 241, 214), tagInk = rgb(240, 200, 102), medal = rgb(229, 180, 58), art = "Sparkles", motion = "embers",
		sound = "plateMythic", rank = 4, switch = "rare",
	},
	Relic = {
		tag = "RELIC", face = rgb(125, 93, 51), inner = rgb(169, 134, 80), edge = rgb(58, 42, 20), lip = rgb(58, 42, 20),
		ink = rgb(243, 230, 196), tagInk = rgb(214, 196, 150), medal = rgb(63, 143, 122), art = "Museum", motion = "dust",
		sound = "plateRelic", rank = 4, switch = "rare",
	},
	Secret = {
		tag = "SECRET", face = rgb(23, 18, 28), inner = rgb(207, 195, 230), edge = rgb(10, 7, 16), lip = rgb(10, 7, 16),
		ink = rgb(246, 241, 251), tagInk = rgb(207, 195, 230), medal = rgb(241, 236, 247), art = "Sparkles", motion = "pearl",
		sound = "plateSecret", rank = 5, switch = "rare",
	},
	Critic = {
		tag = "DON KRITIKO", face = rgb(251, 241, 220), inner = rgb(201, 162, 74), edge = rgb(122, 22, 50), lip = rgb(122, 22, 50),
		ink = rgb(122, 22, 50), tagInk = rgb(154, 106, 30), medal = rgb(143, 26, 54), art = "Star", motion = "glint",
		sound = "plateCritic", rank = 2,
	},
	Event = {
		tag = "MINI EVENT", face = rgb(63, 40, 27), inner = rgb(255, 138, 61), edge = rgb(43, 27, 20), lip = rgb(196, 86, 24),
		ink = rgb(255, 241, 214), tagInk = rgb(255, 178, 122), medal = rgb(255, 138, 61), art = "Clock", motion = nil,
		sound = "eventWarning", rank = 2, switch = "events",
	},
	-- anything else the server sends (an old rarity, a typo): the gold plate without the Legendary tag
	Default = {
		tag = "", face = rgb(217, 164, 65), inner = rgb(240, 200, 102), edge = rgb(138, 95, 22), lip = rgb(122, 83, 20),
		ink = rgb(58, 37, 8), tagInk = rgb(92, 62, 12), medal = rgb(243, 205, 115), art = "Star", motion = "glint",
		sound = "plateLegendary", rank = 1,
	},
}

-- Rarities below Legendary never get a plate: Epic and Rare arrive as toasts (the kinds above), so a busy server
-- doesn't fill the top of the screen.
Notifications.TOAST_RARITIES = { Epic = true, Rare = true }

-- Tag lines: the plate's small caps line. find = a box find (ShipmentService), stock = a skins stall restock.
Notifications.TAG_SUFFIX = { find = "FIND", stock = "AT THE SKINS STALL" }

Notifications.HISTORY_SIZE = 30 -- the bell's ledger keeps the last 30
Notifications.PLATE_QUEUE = 5 -- plates waiting; past this the lowest rank goes (never a higher one)
Notifications.HOLD_WHILE_RESTORING = true -- T0 / T1 toasts wait until the restoration screen closes (T2+ still show)

-- Fonts: two families only. Body = Nunito (every toast, tags, the ledger); Plate = Merriweather (titles on plates and
-- takeover cards). Both are Roblox built-ins (rbxasset://fonts/families).
Notifications.FONT_BODY = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold)
Notifications.FONT_HEAVY = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Heavy)
Notifications.FONT_PLATE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)

-- The style of a toast kind; unknown kinds use Info.
function Notifications.Kind(kind: any)
	return Notifications.KINDS[kind] or Notifications.KINDS.Info
end

-- The style of a plate theme; unknown themes use Default.
function Notifications.Plate(theme: any)
	return Notifications.PLATES[theme] or Notifications.PLATES.Default
end

return Notifications
