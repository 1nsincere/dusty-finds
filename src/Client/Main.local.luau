-- Main.client.luau (StarterPlayerScripts.Client.Main, a Script with RunContext = Client)
-- Purpose: loads every controller in a fixed order, then calls Init on all, then Start on all.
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
	"HudController",
	"InventoryController",
	"DisplayController",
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
	"TutorialController",
	"RoofController", -- Dev 1: hides the roof of the shop you are standing in (environment pass)
	"CameraWallController", -- Dev 1: keeps the third-person camera inside the shop walls (no seeing through them)
	"AdminController", -- Dev 1: Studio-only dev commands (/fly, /tp, /noclip ...); does nothing on the live game
	"AdminPanelController", -- Dev 1: the /admin card (AdminPanel remote shows every command + what it does)
	"RestorationMoreMinigamesController", -- Dev 1: Test, Scrape, Reassemble, Replace minigames (Dwayne registers Wipe/Polish in his own controller)
	"MuseumController", -- Dev 1: the museum Collection pedestal opens the Collection Book
	"WarehouseController", -- Dev 1: the Warehouse supply counter opens the Supply screen (crates are sold only there)
	"MyShopController", -- Dev 1 (Sean approved): 🏠 My Shop HUD button, teleports you back to your own shop (RequestVisit)
	"LightingController", -- Dev 1: day/night cycle, night lamps and window glow (Config.DayNight)
	"CashierController", -- Dev 1: the till screen (count out the change; CashierUpdate / RequestGiveChange)
	"HudSkinController", -- Dev 1: HUD/window/toast skin (warm walnut look, Config.UiSkin); restyle only
	"TravelController", -- Dev 1: Travel menu (map-pin HUD button -> RequestTravel)
	"PlayerListController", -- Dev 1: our own player list (Roblox's is switched off); Players HUD tile / Tab key. Needs HudSkinController first, HudLayoutController after
	"SprintController", -- Dev 1: hold Shift / lightning button to sprint
	"AutoRunController", -- Dev 1: Auto Run (Menu switch / R key): keep walking forward until you take over
	"RideController", -- Sean: ride passes (Ride tile / Q): skates, skateboard, hoverboard + trails for everyone (DF_Ride); Sprint asks it
	"DailyRewardController", -- Sean: Daily reward Menu cell + red dot + 7-day window (RequestClaimDaily); before HudLayoutController, which places the cell
	"GroupRewardController", -- Sean: Group Menu cell + JOIN THE GROUP window (PromptJoinAsync, RequestClaimGroupReward); before HudLayoutController
	"TitlesController", -- Sean: Titles Menu cell + window (wear a Restorer title, claim milestone boxes); before HudLayoutController, which places the cell
	"AchievementsController", -- Sean 2026-12-05: Achievements Menu cell + window (progress, wear the title); before HudLayoutController too
	"HudLayoutController", -- Dev 1: Figma HUD layout: status plate, rails, Menu flyout, chips, notification dock (after the controllers that add HUD buttons)
	"TownsfolkController", -- Sean: ambient townspeople walking the streets (client-only decoration, Config.Townsfolk)
	"StorageShelfController", -- Sean: draws unrestored items on every shop's storage room shelves (StorageShelfService)
	"EditModeController", -- Sean: shop edit mode, move / turn shelves and pedestals (Shared.Layout; docs/09); after HudSkinController
	"LayoutSlotsController", -- Dev 1: "Shop layouts" window (Saved Layouts pass / VIP slots); opened from Edit Mode's Layouts button
	"DecorStallController", -- Dev 1: decor counters in the market rooms (parts tagged DecorStall): open the Decor tab for that room; after ShopController
	"CollectorsCornerController", -- Dev 1: Collector's Corner window (Robux passes, VIP choices, tip jar); Workspace.CollectorsCorner.Counter prompt
	"CornerKeeperController", -- Sean: the Collector's Corner shopkeeper (decor NPC on Workspace.CollectorsCorner.KeeperSpot, idle animation)
	"FlairController", -- Dev 1: pass / VIP cosmetics everyone sees: companion pet, VIP title above the head, Glow Pack bursts (Player attributes from MonetizationService)
	"AuraController", -- Dev 1: collector auras (sparkles + glow by collector tier, DF_CollectorTier); Reduce effects turns them off
	"PreviewController", -- Dev 1: "Try it for 60 seconds" on your own shop (paints and shelf / pedestal skins), client only
	"PaintShopController", -- Dev 1: Paint Bar window (wall / floor paints, always in stock; Workspace.PaintCounter prompt)
	"SkinShopController", -- Sean: skins stall window (stock, restock timer, buy) + your skins (apply); sparkles off with Reduce effects
	"SkinModelController", -- Sean: draws model skins (Assets.Skins) over the shelf / pedestal blocks on this screen, with light + aura
	"SkinShowroomController", -- Sean: live stock showroom behind the Skins Booth counter (Rare+ skins in stock as real models); after SkinModelController
	"SupplyShowroomController", -- Sean: live crate display behind the Supply Crates counter (every Config/Crates box model, lock state per my level)
	"EventBannerController", -- Sean: mini events (Rush Hour): top banner with countdown + the Top 3 results card (EventEnded)
	"FounderArrivalController", -- Sean: the grand welcome when the Founder joins (FounderArrived): overlay, fanfare, light pillar
	"DevAnnouncementController", -- Sean 2026-12-06: dev announcements banner (DevAnnouncement: avatar, name, title, message), every player
	"SecretRevealController", -- Ace: the whole-server SECRET cinematic (Announcement with rarity "Secret" + details)
	"ArchitectArrivalController", -- Ace: the dev title's entrance when THE ARCHITECT joins (B&W world, ink slash, emblem stamp, strike); attributes only
	"ChristmasController", -- Ace: Pasko (Dec 1 - Jan 6) world feel: snow, twinkling tree, parol poles, door string lights
	"CriticController", -- Sean: Don Kritiko's verdict card (CriticVerdict) + mutation effects on the slots
	"MainMenuController", -- Sean: title menu after the loading screen (PLAY / Settings / Updates / Credits); last: hides the HUD until PLAY
}

local controllersFolder = script.Parent:WaitForChild("Controllers")
local controllers = {}

for _, name in ORDER do
	controllers[name] = require(controllersFolder:WaitForChild(name))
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
	controllers[name].Start()
end
LocalPlayer:SetAttribute("DF_ClientReady", true)

if DEBUG then
	print(`[Main] client ready, {#ORDER} controllers started`)
end
