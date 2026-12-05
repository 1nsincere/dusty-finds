-- Seasons.luau (ReplicatedStorage.Shared.Config.Seasons)
-- Purpose: when seasonal shop decor is shown (docs/12, Christmas "Pasko"). DATA + one pure date rule, no game state.
-- Owner: Dev 1 (Ace). Read by: SeasonService (server), SeasonCheck.
-- A season is active between from (month, day) and to (month, day), both days included; it may wrap over New Year (Dec 1 to Jan 6).
-- `pass` = the Config.Monetization pass that unlocks the season's special decor (nil = free for everyone). In Studio the test
-- override attribute `Workspace.SeasonOverride` ("Pasko" = on, "None" = off) beats the calendar.

local Seasons = {}

Seasons.LIST = {
	Pasko = {
		id = "Pasko",
		name = "Pasko (Christmas)",
		fromMonth = 12, fromDay = 1, -- the "Ber months" start earlier in real life; the decor starts Dec 1
		toMonth = 1, toDay = 6, -- Three Kings
		pass = "ThemePasko", -- parol, wreath and belen; the string lights are free for everyone
	},
	-- Beach House: not a season but a permanent paid theme, so `always = true` (SeasonService shows it all year, still only for owners of the pass).
	Beach = {
		id = "Beach",
		name = "Beach House",
		fromMonth = 1, fromDay = 1,
		toMonth = 12, toDay = 31,
		always = true,
		pass = "ThemeBeach", -- striped awning, surfboard, buoy (Facade.Decor_Beach)
	},
	-- Banig Weave: another permanent paid theme (Facade.Decor_Banig: thatched awnings, woven hangings, capiz lanterns, bamboo poles).
	Banig = {
		id = "Banig",
		name = "Banig Weave",
		fromMonth = 1, fromDay = 1,
		toMonth = 12, toDay = 31,
		always = true,
		pass = "ThemeBanig",
	},
	-- Spooky Parlor: permanent paid theme (Facade.Decor_Spooky: cobwebs, hanging bats, pumpkins, floating candles).
	Spooky = {
		id = "Spooky",
		name = "Spooky Parlor",
		fromMonth = 1, fromDay = 1,
		toMonth = 12, toDay = 31,
		always = true,
		pass = "ThemeSpooky",
	},
	-- Retro Arcade and Cozy Cabin: permanent paid themes (Facade.Decor_Arcade / Decor_Cabin), the same way as Beach.
	Arcade = { id = "Arcade", name = "Retro Arcade", fromMonth = 1, fromDay = 1, toMonth = 12, toDay = 31, always = true, pass = "ThemeArcade" },
	Cabin = { id = "Cabin", name = "Cozy Cabin", fromMonth = 1, fromDay = 1, toMonth = 12, toDay = 31, always = true, pass = "ThemeCabin" },
	-- Winter Lodge: permanent paid theme (Facade.Decor_Winter: snow caps, icicles, snowmen, lanterns).
	Winter = {
		id = "Winter",
		name = "Winter Lodge",
		fromMonth = 1, fromDay = 1,
		toMonth = 12, toDay = 31,
		always = true,
		pass = "ThemeWinter",
	},
}

-- Skin-set themes (2026-12-05): permanent shop-front decor (Facade.Decor_Set<Set>, built by tools/studio/BuildSetDecor.luau). No `pass`:
-- the theme can also be claimed free with the whole skin set, so the decor follows the wall paint in use (ShowWithWall) instead.
for _, set in { "Gilded", "Celestial", "Machuca", "Runic", "Galleon", "Cosmic", "Sakura", "Perlas", "Bakunawa" } do
	Seasons.LIST["Set" .. set] = { id = "Set" .. set, name = set .. " theme", fromMonth = 1, fromDay = 1, toMonth = 12, toDay = 31, always = true }
end

local function dayNumber(month: number, day: number): number
	return month * 100 + day
end

-- Is `id` active on this date? Pure.
function Seasons.isActive(id: string, month: number, day: number): boolean
	local s = Seasons.LIST[id]
	if s == nil then
		return false
	end
	local now = dayNumber(month, day)
	local from, to = dayNumber(s.fromMonth, s.fromDay), dayNumber(s.toMonth, s.toDay)
	if from <= to then
		return now >= from and now <= to
	end
	return now >= from or now <= to -- wraps over New Year
end

-- The ids of every season active right now (UTC calendar). `override` ("Pasko" / "None" / nil) is for Studio tests.
function Seasons.activeNow(override: string?, nowTime: number?): { [string]: boolean }
	local active = {}
	if override ~= nil and override ~= "" then
		if override ~= "None" and Seasons.LIST[override] then
			active[override] = true
		end
		return active
	end
	local d = os.date("!*t", nowTime or os.time())
	for id in Seasons.LIST do
		if Seasons.isActive(id, d.month, d.day) then
			active[id] = true
		end
	end
	return active
end

return Seasons
