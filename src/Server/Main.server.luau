-- Main.server.luau (ServerScriptService.Server.Main, a Script)
-- Purpose: loads every service in a fixed order, then calls Init on all, then Start on all (docs/03 §4).
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes and every module in Services/.
-- Why two passes: Init wires services together (no waiting on others), Start connects events,
-- so by the time any Start runs, every service already exists.
-- Every step is wrapped in pcall: one broken service prints a red error and is skipped, instead of a syntax error in
-- (say) a test tool stopping the whole server from booting. Check Output for "[Main] FAILED" after every change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

-- Create the remotes first so they exist before any service or client needs them.
require(ReplicatedStorage.Shared.Remotes)

-- Order matters: later services may depend on earlier ones.
local ORDER = {
	"DataService",
	"PlotService",
	"EconomyService",
	"InventoryService",
	"CollectionBookService",
	"ShipmentService",
	"RestorationService",
	"DisplayService",
	"CustomerService",
	"NpcOutfitService", -- Dev 1: customer outfits (starter looks + live admin edits on every server)
	"CustomerNpcService", -- Sean: customer models/walking/checkout prompt; reacts to CustomerService
	"MessService", -- Dev 1: shop messes + Spotless tip bonus (docs/23)
	"FavorService", -- Dev 1: neighbour favors (docs/23)
	"UpgradeService",
	"LayoutService", -- Dev 1: edit mode server side: validates + saves the shop layout, moves shelves / pedestals (after Plot, Display, Upgrade)
	"ShopSocialService",
	"FriendBoostService", -- Dev 3: friend boost (+5% sale cash per Roblox friend in the server, max 25%; DF_FriendsHere / DF_FriendBoost)
	"DoorbellService", -- Dev 1: doorbell for closed shops (RequestDoorbell / answer / kick; guest collision group + sweep)
	"SettingsService",
	"TutorialService", -- Sean: saves tutorial.step/done (RequestTutorialStep), checked against Shared.Tutorial
	"IntroService", -- Dev 1: new-player intro "The Last Lantern" (docs/24): data.intro, the lantern, RequestIntroBeat
	"DailyRewardService", -- Sean: daily login rewards (RequestClaimDaily; Shared.Daily rules, Config.DailyRewards); after Economy + Shipment
	"GroupRewardService", -- Sean: community group reward + "Shop Insider" title (RequestClaimGroupReward, DF_Insider); uses SkinService.Grant at claim time
	"PotionService", -- Sean 2026-12-08: boost potions: bag, RequestDrinkPotion, timers; Economy.AddXp + Inventory.CompleteSale ask it
	"PlaytimeService", -- Sean 2026-12-08: playtime rewards (minutes played today, RequestClaimPlaytimeReward); gives potions via PotionService
	"StorageShelfService", -- Sean: storage room shelves show each owner's unrestored items (slot attributes, no remotes)
	"SkinService", -- Sean: shelf / pedestal skins: buy at the stall (RequestBuySkin), use (RequestApplySkin), draw on every shop
	"MonetizationService", -- Dev 1: Robux: passes + tip jar (prompt, ownership check, entitlements, theme grants), VIP choices, public cosmetics attributes
	"OfflineEarningsService", -- Sean 2026-12-08: the Offline Earnings pass pays for time away on join (lastOnline); no remotes
	"CollectorService", -- Dev 1: collector score + tier (DF_CollectorScore / DF_CollectorTier player attributes), tier-up message; nothing saved
	"PaintService", -- Dev 1: wall / floor / trim / accent paints: buy at the Paint Bar (RequestBuyPaint), use (RequestApplyPaint), draw on every shop
	"HoursService", -- Dev 1: in-game opening hours: Warehouse Market and shops close at night (Shared.Hours)
	"VipLoungeService", -- Dev 1: the VIP Lounge gate in the market: only VIP owners walk through (collision groups); looks only
	"GFHouseService", -- Dev 1: ShinShin's House near the playground: door opens only for its owner (UserId lock) or her invited guests
	"SeasonService", -- Dev 1: seasonal shop decor (Pasko): shown in season, the special pieces only for owners of the pass
	"BayanihanService", -- Dev 1: Bayanihan Drive (docs/21): points for giving, the park gift pile, Noche Buena; others call AddPoints
	"DoorVisitorService", -- Dev 1: Pasko carolers at shop doors (docs/21): one shop at a time, RequestDoorVisitorChoice; after BayanihanService
	"CashierService", -- Dev 1: the till at the counter (count out the change; RequestGiveChange / CashierUpdate)
	"EventService", -- Sean: mini events (Rush Hour): once a day, warning -> rush -> last orders -> Top 3 card (EventEnded); CustomerService reads it
	"AdminEventService", -- Sean: admin events (Crate Rain, Disco Fever) on this or every server; EventService runs them
	"CriticService", -- Sean: Don Kritiko's visit (the tour, scores, pedestal mutations, Critic's Choice); EventService runs the event
	"ProgressionService", -- Sean: Restorer titles (DF_LevelTitle, RequestSetTitle) + milestone boxes (RequestClaimMilestone); watches DF_Level
	"RobberService", -- Dev 2 / Dev 1: the night robber (WP8/9): sneaky visitors at a few shops every other night, shoo prompt, Tanod post to reclaim
	"StaffService", -- Dev 3 / Dev 1: temporary staff (docs/17): night stock at the jeepney stops (RequestBuyStaff), equip for a shift (RequestEquipStaff), Restorer + Merchandiser jobs
	"TravelService", -- Dev 1: Travel menu teleports (RequestTravel; places in Config.Travel)
	"AnnounceService", -- Sean: dev announcements to every server (MessagingService, text filtered); the admin panel sends them
	"AdminService", -- Dev 1: live admin chat commands (/admin), only for Config.Admins user ids
	"LeaderboardService", -- Dev 1: keeps the two Park boards (top earners / most valuable item) updated with avatar headshots
	"JeepneyService", -- Dev 1: ambient jeepneys on the entrance-level loop (TownT2.Transit), Sakay prompt
	"TricycleService", -- Dev 1: ambient tricycles (TownT2.Transit.TrikeRoutes, TODA stand), shares Lib/TrafficRules with the jeepneys
	"DevTools", -- Studio only: does nothing on live servers
}

local servicesFolder = script.Parent:WaitForChild("Services")
local services = {}
local failed: { [string]: boolean } = {}

local function fail(name: string, step: string, err: any)
	failed[name] = true
	services[name] = nil
	warn(`[Main] FAILED {step} of {name}: {tostring(err)}`)
end

for _, name in ORDER do
	local ok, result = pcall(function()
		return require(servicesFolder:WaitForChild(name))
	end)
	if ok then
		services[name] = result
	else
		fail(name, "load", result)
	end
end

for _, name in ORDER do
	if not failed[name] then
		local ok, err = pcall(services[name].Init, services)
		if not ok then
			fail(name, "Init", err)
		end
	end
end

for _, name in ORDER do
	if not failed[name] then
		local ok, err = pcall(services[name].Start)
		if not ok then
			fail(name, "Start", err)
		end
	end
end

require(script.Parent.Lib.MovementTelemetry).Start()

if DEBUG then
	local started = 0
	for _, name in ORDER do
		if not failed[name] then
			started += 1
		end
	end
	print(`[Main] server ready, {started}/{#ORDER} services started`)
end
