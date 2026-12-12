-- Main.client.luau (StarterPlayerScripts.Client.Main, a Script with RunContext = Client)
-- Purpose: loads the EAGER controllers in a fixed order (Init on all, then Start on all); the rest load lazily on first
-- use / on approach (Phase 3.1 of the perf plan: a player who never visits the museum never pays for the museum).
-- Owner: Dev 3 (Sean) for UI controllers; Dev 1 (Ace) set up this skeleton. Depends on: Shared.Remotes, Controllers/.
-- Same two-pass pattern as the server so controllers can find each other in Init.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

-- Waits until the server has created the remotes.
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

-- Load my data before any controller starts, so the HUD and menus can read it immediately.
-- If loading fails the game still starts (UI shows placeholders) instead of hanging here.
local ClientState = require(script.Parent:WaitForChild("ClientState"))
ClientState.Load()
-- the loading screen (ReplicatedFirst.Loading.LoadingScreen) watches these local attributes to fill its bar
-- (Sean, 2026-11-25; keep these when merging Main.local: without them the loading screen waits its full 40 s)
local LocalPlayer = game:GetService("Players").LocalPlayer
LocalPlayer:SetAttribute("DF_SfxOn", ClientState.Get("settings.sfx") ~= false) -- its sound effects follow Settings
LocalPlayer:SetAttribute("DF_SaveLoaded", true)

local ORDER = {
	"SoundController", -- Dev 1: music, ambience, UI + game sounds (Config.Sounds); first so other controllers can call it
	"GraphicsController", -- Dev 1: adaptive quality tiers + FPS monitor (perf plan Phase 4); reversible, High = today's look
	"HudController",
	"InventoryController",
	"DisplayController",
	"FavorController", -- Dev 3: my active neighbour favor + drop button (docs/23)
	"DiscoveryController",
	"RestorationController",
	"RestorationUIController", -- Sean: Restoration screen (chips, hint, progress, finish card)
	"RestorationMinigamesController", -- Dwayne: real Wipe/Polish adapters; keep with its module
	"ShopController",
	"CollectionController",
	"CustomerUIController",
	"SettingsController",
	"VisitController", -- Sean: 👥 Visit window (RequestVisit)
	"DoorbellController", -- Dev 1: the owner's doorbell card (DoorbellPrompt request / admitted / cancel; answer + kick)
	"IntroController", -- Dev 1: the new-player intro "The Last Lantern" (docs/24); only while intro.done is false; the tutorial waits for it
	"TutorialController",
	"NewcomerDayController", -- Ace: first-time players see 8 AM and open shops until the tutorial ends (DF_Newcomer)
	"RoofController", -- Dev 1: hides the roof of the shop you are standing in (environment pass)
	"CameraWallController", -- Dev 1: keeps the third-person camera inside the shop walls (no seeing through them)
	"AdminController", -- Dev 1: Studio-only dev commands (/fly, /tp, /noclip ...); does nothing on the live game
	"AdminPanelController", -- Dev 1: the /admin card (AdminPanel remote shows every command + what it does)
	"TownOutfitController", -- Dev 1: re-clothes town NPCs when an admin changes a townsfolk look
	"RestorationMoreMinigamesController", -- Dev 1: Test, Scrape, Reassemble, Replace minigames (Dwayne registers Wipe/Polish in his own controller)
	"MyShopController", -- Dev 1 (Sean approved): 🏠 My Shop HUD button, teleports you back to your own shop (RequestVisit)
	"LightingController", -- Dev 1: day/night cycle, night lamps and window glow (Config.DayNight)
	"CashierController", -- Dev 1: the till screen (count out the change; CashierUpdate / RequestGiveChange)
	"HudSkinController", -- Dev 1: HUD/window/toast skin (warm walnut look, Config.UiSkin); restyle only
	"TravelController", -- Dev 1: Travel menu (map-pin HUD button -> RequestTravel)
	"StaffController", -- Dev 3 / Dev 1: Staff window (Hiring Board + my hired staff; RequestHireStaff / RequestFireStaff), HUD button; docs/17
	"PlayerListController", -- Dev 1: our own player list (Roblox's is switched off); Players HUD tile / Tab key. Needs HudSkinController first, HudLayoutController after
	"SprintController", -- Dev 1: hold Shift / lightning button to sprint
	"AutoRunController", -- Dev 1: Auto Run (Menu switch / R key): keep walking forward until you take over
	"RideController", -- Sean: ride passes (hotbar gear / Q / My Perks; HUD tile hidden): skates, skateboard, hoverboard + trails for everyone (DF_Ride); Sprint asks it
	"PayongController", -- Gears (2026-12-12): the Payong gear glides like a small paraglider when you fall from up high (Config.Gears)
	"PhoneCameraController", -- Gears (2026-12-12): the Selfie Camera gear: selfie / rear phone view that follows you, Flip + Snap (Config.Gears)
	"DailyRewardController", -- Sean: Daily reward Menu cell + red dot + 7-day window (RequestClaimDaily); before HudLayoutController, which places the cell
	"GroupRewardController", -- Sean: Group Menu cell + JOIN THE GROUP window (PromptJoinAsync, RequestClaimGroupReward); before HudLayoutController
	"TitlesController", -- Sean: Titles Menu cell + window (wear a Restorer title, claim milestone boxes); before HudLayoutController, which places the cell
	"AchievementsController", -- Sean 2026-12-05: Achievements Menu cell + window (progress, wear the title); before HudLayoutController too
	"PlaytimeController", -- Sean 2026-12-08: Playtime Menu cell + window (6 rewards, MY POTIONS button); before HudLayoutController too
	"PotionController", -- Sean 2026-12-08: boost timer chips in the HUD top row (DF_Boost*Ends); tap opens Inventory -> Items
	"HudLayoutController", -- Dev 1: Figma HUD layout: status plate, rails, Menu flyout, chips, notification dock (after the controllers that add HUD buttons)
	"TownsfolkController", -- Sean: ambient townspeople walking the streets (client-only decoration, Config.Townsfolk)
	"VehicleDressController", -- Ace: rolling wheels + a seated driver on each jeepney / Ape (client-only, follows each Root)
	"EditModeController", -- Sean: shop edit mode, move / turn shelves and pedestals (Shared.Layout; docs/09); after HudSkinController
	"DecorStallController", -- Dev 1: decor counters in the market rooms (parts tagged DecorStall): open the Decor tab for that room; after ShopController
	"FlairController", -- Dev 1: pass / VIP cosmetics everyone sees: companion pet, VIP title above the head, Glow Pack bursts (Player attributes from MonetizationService)
	"AuraController", -- Dev 1: collector auras (sparkles + glow by collector tier, DF_CollectorTier); Reduce effects turns them off
	"FounderArrivalController", -- Sean: the grand welcome when the Founder joins (FounderArrived): overlay, fanfare, light pillar
	"AlasArrivalController", -- Ace: the ALAS join logo (AlasArrived)
	"DevAnnouncementController", -- Sean 2026-12-06: dev announcements banner (DevAnnouncement: avatar, name, title, message), every player
	"SecretRevealController", -- Ace: the whole-server SECRET cinematic (Announcement with rarity "Secret" + details)
	"FindBeamController", -- Ace 2026-12-07: light beam over the shop of whoever unearthed a Relic / Mythic / Secret (Announcement { find = true }); docs/20
	"AlertController", -- Ace 2026-12-07: takeover cards (robber Tanod notice, Don Kritiko invitation), last-orders plate + tick; docs/19
	"NotificationBellController", -- Ace 2026-12-07: the bell + ledger (last 30 notifications); docs/19
	"ArchitectArrivalController", -- Ace: the dev title's entrance when THE ARCHITECT joins (B&W world, ink slash, emblem stamp, strike); attributes only
	"DoorVisitorController", -- Bayan Life (docs/21): carolers at shop doors (Workspace Carolers* attributes) + the owner's choice card
	"ChristmasController", -- Ace: Pasko (Dec 1 - Jan 6) world feel: snow, twinkling tree, parol poles, door string lights
	"CriticController", -- Sean: Don Kritiko's verdict card (CriticVerdict) + mutation effects on the slots
	"MainMenuController", -- Sean: title menu after the loading screen (PLAY / Settings / Updates / Credits); last: hides the HUD until PLAY
}

local controllersFolder = script.Parent:WaitForChild("Controllers")
local controllers = {}

for _, name in ORDER do
	controllers[name] = require(controllersFolder:WaitForChild(name))
end

-- ===== Phase 3.1: lazy controllers (perf plan) =====
-- The controllers below no longer load at join. Each gets a stub in the shared `controllers` table: the first time anything
-- calls into the stub (a HUD button, another controller, a prompt handler), the real module loads (require + Init + Start)
-- and the call goes through. On top of that, a trigger list loads them when the player gets near the part of the world
-- that needs them, so the counters/prompts are always ready before the player can reach them.
-- Removed from ORDER: Museum, Warehouse, SupplyShowroom, PaintShop, SkinShop, SkinShowroom, SkinModel, StorageShelf,
-- CollectorsCorner, CornerKeeper, EventBanner (triggers) + Preview, LayoutSlots (pure stub access).
-- Kept eager on purpose: input hooks (Sprint/Ride/AutoRun), HUD + layout (HudSkin/HudLayout/PlayerList), core gameplay
-- (Hud/Inventory/Display/Shop/Cashier/Restoration...), remotes that must be connected before they fire (Doorbell, Critic,
-- Founder/Secret/Architect), and ambience visible from spawn (Townsfolk, Christmas, MainMenu flyover).

local lazyLoaded: { [string]: any } = {}
local lazyLoading: { [string]: boolean } = {}

local function loadLazy(name: string)
	if lazyLoaded[name] or lazyLoading[name] then
		return
	end
	lazyLoading[name] = true
	local moduleScript = controllersFolder:FindFirstChild(name)
	if not moduleScript then
		lazyLoading[name] = nil
		warn("[Main] lazy controller missing from Controllers folder: " .. name)
		return
	end
	local module = require(moduleScript)
	module.Init(controllers)
	module.Start()
	lazyLoaded[name] = module
	controllers[name] = module -- swap the stub for the real module (OneWindow and friends can then tell them apart)
	lazyLoading[name] = nil
	if DEBUG then
		print("[Main] lazy-loaded " .. name)
	end
end

local function makeStub(name: string)
	-- Lazy is a REAL key on the stub (found before __index runs), so `stub.Lazy` never triggers a load; every other
	-- key loads the module first and then forwards, so references captured before the load keep working forever.
	local stub = { Lazy = true }
	setmetatable(stub, {
		__index = function(_, key)
			loadLazy(name)
			local module = lazyLoaded[name]
			return if module then module[key] else nil
		end,
	})
	return stub
end

-- what loads each lazy controller besides calls through its stub: `near` = walk close to this workspace path
-- (a table means any of them; `each` = check every child of the resolved folder, e.g. each plot), `attribute` = a
-- workspace attribute turning on (mini events). Anchors resolve streaming-safely every poll, so a district that
-- has not streamed in yet simply is not checked until it is.
local LAZY = {
	{ near = "Environment.Districts.Museum.CollectionPedestal", radius = 150, load = { "MuseumController" } },
	-- anchor on what you walk up to, not the district model: the Warehouse model centre is ~520 studs from its counter, so the old trigger never fired
	{ near = "Environment.Districts.Warehouse.SupplyCounter", radius = 150, load = { "WarehouseController", "SupplyShowroomController" } },
	{ near = "PaintCounter", radius = 100, load = { "PaintShopController", "ShopLooksController" } },
	{ near = { "SkinStall", "ShelfStall" }, radius = 150, load = { "SkinShopController", "SkinShowroomController", "ShopLooksController" } },
	{ near = "CollectorsCorner", radius = 150, load = { "CollectorsCornerController", "CornerKeeperController" } },
	-- Bayan Life (docs/21): the park's cast only exists for players near the central park
	{ near = "CanalTownWow.BayanPark.Benches.Bench1", radius = 260, load = { "ParkLifeController", "ChismisBoardController" } },
	-- the shop plots: shelf skins + storage items draw when the player is near any plot (their own shop included)
	{ near = "Plots", each = true, radius = 250, load = { "SkinModelController", "StorageShelfController" } },
	-- mini events: the banner only matters while an event phase is running
	{ attribute = "EventPhase", load = { "EventBannerController" } },
	-- Sean 2026-12-06: also when an event is COMING (its info card + countdown chip, before any phase) and on a robber
	-- night (the ROBBER NIGHT chip + card live in the banner too; a robber night sets no EventPhase)
	{ attribute = "EventNextId", load = { "EventBannerController" } },
	{ attribute = "RobberNightUntil", load = { "EventBannerController" } },
}
local LAZY_ACCESS = { -- no trigger at all: these load purely on first use through their stub
	"PreviewController", -- Try / TryTheme, called by the paint / skins / corner windows when a Try button is pressed
	"LayoutSlotsController", -- opened from Edit Mode's Layouts button
}

for _, name in LAZY_ACCESS do
	controllers[name] = makeStub(name)
end
for _, trigger in LAZY do
	for _, name in trigger.load do
		if controllers[name] == nil then
			controllers[name] = makeStub(name)
		end
	end
end

for _, name in ORDER do
	controllers[name].Init(controllers)
end

-- The StarterGui screens (HUD, Inventory, Supply...) are only copied into PlayerGui when the character first spawns. On a slow
-- join that can be well after the save loads, and the controllers give each screen 10-15 s, so they gave up and the HUD stayed
-- broken (Sean 2026-12-05). Wait for the screens here, once, before any controller starts.
local SCREENS_WAIT_SECONDS = 120
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
if game:GetService("StarterGui"):FindFirstChild("HUD") and playerGui:FindFirstChild("HUD") == nil then
	local waitStart = os.clock()
	while playerGui:FindFirstChild("HUD") == nil and os.clock() - waitStart < SCREENS_WAIT_SECONDS do
		task.wait(0.2)
	end
	if DEBUG then
		print(("[Main] waited %.1f s for the screens (character spawn)"):format(os.clock() - waitStart))
	end
	if playerGui:FindFirstChild("HUD") == nil then
		warn("[Main] PlayerGui.HUD still missing after " .. SCREENS_WAIT_SECONDS .. " s: starting anyway")
	end
end

for _, name in ORDER do
	local startedAt = os.clock()
	controllers[name].Start()
	local took = os.clock() - startedAt
	if DEBUG and took > 0.25 then
		-- a Start that yields holds up every controller after it AND the loading screen (it waits for DF_ClientReady)
		print(("[Main] slow Start: %s took %.2f s"):format(name, took))
	end
end
LocalPlayer:SetAttribute("DF_ClientReady", true)

-- Watch the lazy triggers: proximity to their part of the world, or the event attribute flipping on. A slow poll is
-- plenty (the player walks; nothing here teleports mid-frame), and it stops once every proximity trigger has fired.
task.spawn(function()
	local function fire(trigger)
		for _, name in trigger.load do
			task.spawn(loadLazy, name)
		end
	end
	for _, trigger in LAZY do
		if trigger.attribute then
			local attr = trigger.attribute
			if workspace:GetAttribute(attr) ~= nil then
				fire(trigger) -- joined mid-event
			else
				local conn
				conn = workspace:GetAttributeChangedSignal(attr):Connect(function()
					if workspace:GetAttribute(attr) ~= nil then
						conn:Disconnect()
						fire(trigger)
					end
				end)
			end
		end
	end
	local function anchorPosition(instance: Instance): Vector3?
		if instance:IsA("BasePart") then
			return instance.Position
		elseif instance:IsA("Model") then
			return instance:GetPivot().Position
		end
		return nil
	end
	local function resolve(path): Instance?
		local current: Instance = workspace
		local segments = if type(path) == "string" then string.split(path, ".") else path
		for _, segment in segments do
			current = current:FindFirstChild(segment)
			if not current then
					return nil
				end
		end
		return current
	end
	local remaining = 0
	for _, trigger in LAZY do
		if trigger.near then
			remaining += 1
		end
	end
	while remaining > 0 do
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			for _, trigger in LAZY do
				if trigger.near and not trigger.fired then
					local paths = if type(trigger.near) == "table" then trigger.near else { trigger.near }
					for _, path in paths do
						local anchor = resolve(path)
						if anchor then
							local targets = if trigger.each then anchor:GetChildren() else { anchor }
							for _, target in targets do
								local pos = anchorPosition(target)
								if pos and (pos - root.Position).Magnitude <= trigger.radius then
									trigger.fired = true
									remaining -= 1
									fire(trigger)
									break
								end
							end
						end
						if trigger.fired then
							break
						end
					end
				end
			end
		end
		if remaining > 0 then
			task.wait(0.5)
		end
	end
end)

if DEBUG then
	print(`[Main] client ready, {#ORDER} controllers started`)
end
