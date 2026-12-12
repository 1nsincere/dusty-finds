-- Remotes.luau (ReplicatedStorage.Shared.Remotes)
-- Purpose: the ONE place every RemoteEvent/RemoteFunction is declared (docs/03_Architecture.md §6).
-- Owner: Dev 1 (Ace). Depends on: nothing.
-- The server creates them inside ReplicatedStorage.Remotes; the client waits for them and uses the same names.
-- Adding a remote = add its name below AND update docs/03_Architecture.md §6.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

-- Client -> Server requests (server must validate every one; handlers come with each feature)
local CLIENT_TO_SERVER = {
	"RequestOpenBox",
	"RequestBuyCrate",
	"RequestClaimFreeDelivery",
	"RequestStartRestore",
	"ReportStepComplete",
	"RequestExitRestore",
	"RequestPlaceDisplay",
	"RequestPlaceExhibit",
	"RequestRemoveFromSlot",
	"RequestSetKeep", -- (slotIndex, keep) my shelf item: true = shown but never sold, false = for sale (DisplayService)
	"RequestAcceptFavor", -- (neighbourId) take that neighbour's favor at a favor board; only near a board (FavorService, docs/33)
	"RequestDropFavor", -- () give up my active neighbour favor (FavorService, docs/23)
	"RequestBuyStaff", -- (slot) buy the person in place 1..3 on the jeepney stop bench (StaffService, docs/17; cash only, near the bench)
	"RequestEquipStaff", -- (id) put one of my owned staff to work for a shift; they can't be taken off before it ends (StaffService)
	"RequestDeclineCustomer", -- (slotIndex) owner turns away the customer who wants that shelf item, then takes it back (docs/23)

	"RequestQuickSell",
	"RequestBuyUpgrade",
	"RequestUnequipDecor", -- decor: (upgradeId) toggle a decor piece you own between shown in the shop and stored away (server checks you own it; it stays bought)

	"RequestVisit",
	"RequestSaveSettings",
	"RequestTutorialStep",
	"RequestIntroBeat", -- intro (docs/24): (beat) "I finished beat N" (0 = skip); IntroService accepts only saved beat + 1 and checks the real condition
	"RequestGiveChange", -- cashier: (amount) the change the owner counted out for the customer at the till
	"RequestCloseCashier", -- cashier: owner closed the till window (the customer keeps waiting / auto-checks out)
	"RequestTravel", -- travel menu: (placeId) teleport to a Config.Travel place (server checks id, cooldown, state)
	"RequestBuySkin", -- skins stall: (skinId) buy a skin that is in stock right now (server checks stock, owned, cash, distance)
	"RequestApplySkin", -- skins: (kind "Shelf"|"Pedestal", skinId or "" for classic) use an owned skin in your shop
	"RequestBuyPaint", -- paint bar: (paintId) buy a wall / floor paint (always in stock; server checks owned, cash, distance to Workspace.PaintCounter)
	"RequestApplyPaint", -- paints: (kind "Wall"|"Floor", paintId or "" for the original look) use an owned paint in your shop
	"RequestBuyTheme", -- paint bar: (themeId) buy a whole look (4 paints) at the bundle price; free themes cost $0; pass themes are refused (Robux pass); server checks distance, cash, owned paints
	"RequestApplyTheme", -- paint bar: (themeId) use a theme you own (all 4 paints at once; "starter" resets to the default look)
	"RequestSetWishlist", -- skins stall: (skinId, on) pin or unpin a skin you want; you get a toast when it is in stock (notify only, never changes the odds)
	"RequestPurchasePass", -- Collector's Corner: (passKey) open Roblox's purchase window for a pass (the server checks the key, owned, comingSoon; saves only after Roblox confirms ownership)
	"RequestPurchaseProduct", -- Collector's Corner tip jar: (productKey) open Roblox's purchase window for a tip
	"RequestRedeemVoucher", -- skins stall: (skinId) spend one Epic / Legendary skin voucher on a skin of that rarity (server checks the voucher, the skin, owned)
	"RequestSetRide", -- (passId or "") hop on a ride pass you own (Roller Skates / Skateboard / Hoverboard) or step off; server checks the pass, sets DF_Ride
	"RequestSetShopSound", -- (kind "music"|"doorbell", choice id or "") Music Box / Doorbell pass pick; server checks the pass and the Config/Sounds list
	"RequestSetVip", -- VIP: (field "title"|"pet"|"petColor"|"auraStyle", value) cosmetic choice; server checks VIP, the choice list, and filters a custom title
	"RequestSaveLayoutSlot", -- edit mode: (slot 1-4) copy your SAVED shop layout into a layout slot (needs the Saved Layouts pass or VIP; LayoutService.SaveSlot)
	"RequestLoadLayoutSlot", -- edit mode: (slot 1-4) put a saved layout slot on your shop; validated like a normal save, all or nothing (LayoutService.LoadSlot)
	"RequestSaveLayout", -- edit mode: ({ [pieceId] = { x, z, rot, floor } }) the whole moved-pieces layout; server validates all-or-nothing (LayoutService)
	"RequestDisposeItems", -- inventory: ({ uid, ... }) throw away Dirty items for DisposeFraction of their est. value (server re-checks each)
	"RequestDoorbell", -- doorbell: (ownerUserId) ring the bell of a closed shop
	"RequestDoorbellAnswer", -- doorbell: (visitorUserId, accept) owner lets a visitor in or declines
	"RequestKickVisitor", -- doorbell: (visitorUserId) owner sends a guest back out of their shop
	"RequestClaimDaily", -- daily reward: () claim today's login reward (DailyRewardService works out the day, streak and reward from saved data)
	"RequestClaimGroupReward", -- group reward: () claim the one-time community group reward (GroupRewardService checks membership with Roblox)
	"RequestClaimPlaytimeReward", -- playtime rewards: (index 1..#Config.Playtime.Rewards) (PlaytimeService: the server counts the minutes; reached, not taken today, box pile / potion bag has room)
	"RequestDrinkPotion", -- potions: (kind "Money"|"Xp"|"Super") drink one from the bag (PotionService: owned, boost not already at the 60 min cap)
	"RequestGuessPrice", -- mini events: (amount) my guess for this Guess the Price round (EventService: integer 0..maxGuess, one per round, only while a round is open)
	"RequestSetTitle", -- titles: (titleId or "" for Auto) the Restorer title to wear (ProgressionService: known id, owned by level / attribute)
	"RequestClaimMilestone", -- titles: (level) take a milestone box (ProgressionService: a milestone, reached, not taken, delivery spot has room)
	"RequestAdminAction", -- admin panel: (action, ...) a panel button (AdminService: sender must be in Config/Admins, known action, typed args, 5 per second)
	"RequestDoorVisitorChoice", -- carolers at my door: (visitId, choice "Small"|"Big"|"Item"|"Decline") (DoorVisitorService: my shop, that visit, not answered yet; the server picks the item and the amount)
	"RequestAnnounceFind", -- reveal cutscene: (uid) my Relic / Mythic / Secret reveal is over, tell the server now (ShipmentService: only a find it is holding back for me, once; it announces anyway after 120 s)
}

-- Server -> Client notifications
local SERVER_TO_CLIENT = {
	"StateChanged",
	"Notify",
	"BoxOpened",
	"RestoreSession",
	"ItemRestored",
	"SaleMade",
	"Announcement",
	"CashierUpdate", -- cashier: { state = "open"|"wrong"|"done"|"closed", due, paid, item, attempts }
	"AdminPanel", -- admin: the /admin card (command list + what each does; only fired at Shared.Config.Admins ids)
	"DoorbellPrompt", -- doorbell: { type = "request", visitorName, visitorUserId } / { type = "admitted", ... } (owner's card shows Send out) / { type = "cancel" } (request expired, visit ended)
	"EventEnded", -- mini events: { eventId, name, hotCategory?, top = { { userId, name, score, count } x up to 3 }, you = { rank, score, count }? } (EventService; how score / count show: Config/Events results)
	"FounderArrived", -- the Founder joined: { userId, name } to everyone (GroupRewardService, Sean 2026-11-29); FounderArrivalController shows the grand welcome
	"AlasArrived", -- Ace joined this server: { userId } to everyone in it (GroupRewardService); AlasArrivalController shows the ALAS logo
	"CriticVerdict", -- Don Kritiko judged MY shop: { stars, score, parts, review, mutations = { { itemId, mutation, name, mult } } } (CriticService)
	"DevAnnouncement", -- a dev announcement for everyone: { id, userId, name, displayName, text (filtered), style, title } (AnnounceService; all servers via MessagingService)
}

-- The only RemoteFunction we allow (client asks once for its full data after the profile loads)
local FUNCTIONS = {
	"GetInitialState",
}

local FOLDER_NAME = "Remotes"
local Remotes = {}

local folder
if RunService:IsServer() then
	-- Server creates the remotes once, so every player sees the same objects.
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	local function make(className: string, name: string)
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		Remotes[name] = remote
	end
	for _, name in CLIENT_TO_SERVER do make("RemoteEvent", name) end
	for _, name in SERVER_TO_CLIENT do make("RemoteEvent", name) end
	for _, name in FUNCTIONS do make("RemoteFunction", name) end
	if DEBUG then
		print(`[Remotes] server created {#CLIENT_TO_SERVER + #SERVER_TO_CLIENT} events + {#FUNCTIONS} function`)
	end
else
	-- Client waits for the server to finish creating them.
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	for _, list in { CLIENT_TO_SERVER, SERVER_TO_CLIENT, FUNCTIONS } do
		for _, name in list do
			Remotes[name] = folder:WaitForChild(name)
		end
	end
	if DEBUG then
		print("[Remotes] client found all remotes")
	end
end

return Remotes
