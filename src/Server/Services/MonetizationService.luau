-- MonetizationService.luau (ServerScriptService.Server.Services.MonetizationService)
-- Purpose: everything Robux (docs/11, docs/12 Stage 5, approved by Ace 2026-11-25): opens the Roblox purchase prompt for a pass or
-- a tip (RequestPurchasePass / RequestPurchaseProduct), checks with Roblox that a pass is really owned, saves it as
-- data.entitlements, hands out what a pass includes (theme paints + skins), keeps the VIP cosmetic choices (RequestSetVip) and
-- publishes the cosmetics other players can see (Player attributes DF_VIP, DF_Pet, DF_PetColor, DF_Title, DF_AuraStyle,
-- DF_Glow). The tip jar thanks the player and gives nothing else. Cash packs and potion products (Sean 2026-12-08, Ace OK) give
-- cash / potions through a receipt saved together with its purchase id (data `receipts`), so a repeat never gives twice.
-- A receipt answers PurchaseGranted only after a ProfileStore save holding the grant has landed (DataService.ConfirmSaved,
-- docs/34 A4-1); otherwise NotProcessedYet, and Roblox's retry finds the purchase id already there.
-- Owner: Dev 1 (Ace). Depends on: DataService, EconomyService (AddCash), PotionService (Give), Shared.Config.Monetization,
-- MarketplaceService + PolicyService (both replaceable for tests), TextService (title filter).
--
-- Rules (docs/05 K, changed 2026-12-08): server-authoritative. The CLIENT only asks; the pass is saved only after Roblox says the
-- player owns it. Nothing sold is random and nothing changes odds. Robux cash can buy crates, so every `cashLinked` product or pass
-- is refused to players PolicyService marks ArePaidRandomItemsRestricted (and to anyone whose policy isn't known yet); the Player
-- attribute DF_PaidRandomRestricted tells the store to hide them. A pass id of 0 in the config = not created on Roblox yet:
-- refused as comingSoon.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local RemoteGuard = require(script.Parent.Parent.Lib.RemoteGuard)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Config = require(ReplicatedStorage.Shared.Config.Monetization)
local Skins = require(ReplicatedStorage.Shared.Config.Skins)
local Themes = require(ReplicatedStorage.Shared.Config.Themes) -- skin-set theme passes need 1+ piece of the set
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds) -- Music Box / Doorbell choice lists

-- the three devs (Ace, Sean, Dwayne) wear the One of One title: it is the admin list (Shared.Config.Admins)
local DevAdmins = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Admins"))
local TitleConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Titles"))

local MonetizationService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("MonetizationService", DEBUG)

local DataService = nil
local EconomyService = nil -- cash packs (AddCash)
local PotionService = nil -- potion products (Give)
local market: any = MarketplaceService -- tests swap this for a fake (SetMarketplace)
local thanked: { [any]: { [any]: boolean } } = {} -- [player][PurchaseId] -> already thanked (cleared when the player leaves)

-- First thank-you for this purchase id on this server? Marks it, so a retried receipt doesn't thank twice.
local function firstThanks(player: any, purchaseId: any): boolean
	local mine = thanked[player] or {}
	thanked[player] = mine
	if mine[purchaseId] then
		return false
	end
	mine[purchaseId] = true
	return true
end

local playerById = function(userId: number): any
	return Players:GetPlayerByUserId(userId)
end

-- ===== Paid random items policy (docs/05 K3) =====
-- [player] = true (restricted) / false (allowed). Missing = not known yet, treated as restricted (safe side).
local restricted: { [any]: boolean } = {}
local policyLookup = function(player: any): any
	return PolicyService:GetPolicyInfoForPlayerAsync(player)
end

-- Tests only: replace the PolicyService call (fn(player) -> { ArePaidRandomItemsRestricted = bool }, or error).
function MonetizationService.SetPolicyLookup(fn: (any) -> any)
	policyLookup = fn
end

-- Asks Roblox once (yields). A failed call leaves the player restricted until the next try.
function MonetizationService.RefreshPolicy(player: any): boolean
	local ok, info = pcall(policyLookup, player)
	if ok and type(info) == "table" then
		restricted[player] = info.ArePaidRandomItemsRestricted == true
	else
		log.warn("PolicyService failed, cash-linked products stay hidden for now: " .. tostring(info))
	end
	local blocked = restricted[player] ~= false
	if typeof(player) == "Instance" then
		player:SetAttribute("DF_PaidRandomRestricted", blocked)
	end
	return blocked
end

-- True = this player must not be offered anything that gives cash (it can buy crates = paid random items).
function MonetizationService.IsRestricted(player: any): boolean
	return restricted[player] ~= false
end

-- Tests only: swap Roblox's purchase API and the player lookup for fakes on their own copy of this service.
function MonetizationService.SetMarketplace(fake: any?, lookup: ((number) -> any)?)
	market = fake or MarketplaceService
	if lookup then
		playerById = lookup
	end
end

local function notify(player: any, text: string)
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, "Info", text)
	end
end

-- ===== Ownership =====

function MonetizationService.Has(player: any, passId: string): boolean
	local entitlements = DataService.GetValue(player, "entitlements")
	return type(entitlements) == "table" and entitlements[passId] == true
end

-- Services that follow pass ownership (RideGearService: the ride gears in the Backpack). Each callback runs after every
-- PublishCosmetics, which ends every pass change (join-time check, a purchase, a pass taken back). Callbacks must be safe to
-- call often and with test players that are not real Players.
local passListeners: { (any) -> () } = {}
function MonetizationService.OnPassesChanged(callback: (any) -> ())
	table.insert(passListeners, callback)
end

-- What other players can see (attributes replicate to everyone). Called whenever a pass or a VIP choice changes.
function MonetizationService.PublishCosmetics(player: any)
	if not Validate.isPlayer(player) then
		return
	end
	local vip = MonetizationService.Has(player, "VIP")
	local vipData = DataService.GetValue(player, "vip")
	vipData = if type(vipData) == "table" then vipData else {}
	local pet = nil
	if vip and vipData.pet ~= "" and vipData.pet ~= nil then
		pet = vipData.pet
	elseif vip or MonetizationService.Has(player, "Companion") then
		pet = "Cat" -- the Companion pass (or VIP before choosing) comes with a default friend
	end
	local function set(name: string, value: any)
		if player:GetAttribute(name) ~= value then
			player:SetAttribute(name, value)
		end
	end
	set("DF_VIP", if vip then true else nil)
	-- THE ARCHITECT: Ace only; the other devs get Lead Developer (2026-12-04)
	local architect = player.UserId == TitleConfig.ArchitectUserId
	set("DF_OneOfOne", if architect then true else nil)
	set("DF_Developer", if not architect and DevAdmins[player.UserId] ~= nil then true else nil)
	set("DF_Pet", pet)
	set("DF_PetColor", if pet and vipData.petColor ~= "" then vipData.petColor else nil)
	set("DF_Title", if vip and vipData.title ~= "" then vipData.title else nil)
	set("DF_AuraStyle", if vip and vipData.auraStyle ~= "" then vipData.auraStyle else nil)
	set("DF_Glow", if MonetizationService.Has(player, "GlowPack") then true else nil)
	-- a ride (RequestSetRide) stays only while its pass is owned
	local ride = player:GetAttribute("DF_Ride")
	if ride ~= nil and not MonetizationService.Has(player, ride) then
		set("DF_Ride", nil)
	end
	-- the shop's sound (Music Box / Doorbell passes): every client inside this player's shop plays it (SoundController)
	local shopSounds = DataService.GetValue(player, "shopSounds")
	shopSounds = if type(shopSounds) == "table" then shopSounds else {}
	local music = shopSounds.music
	local bell = shopSounds.doorbell
	set("DF_ShopMusic", if MonetizationService.Has(player, "MusicBox") and Sounds.findChoice(Sounds.MUSIC_BOX, music) then music else nil)
	set("DF_ShopBell", if MonetizationService.Has(player, "Doorbell") and Sounds.findChoice(Sounds.DOORBELLS, bell) then bell else nil)
	for _, callback in passListeners do
		task.spawn(callback, player) -- spawned: a listener's error never stops a grant
	end
end

-- Saves the pass and gives what it includes. Safe to call twice. `silent` = no thank-you (the join-time re-check).
-- Returns ok, reason ("unknown", "noData", "saveFailed").
function MonetizationService.Grant(player: any, passId: string, silent: boolean?): (boolean, string?)
	local pass = Config.BY_PASS[passId]
	if pass == nil then
		return false, "unknown"
	end
	local entitlements = DataService.GetValue(player, "entitlements")
	if type(entitlements) ~= "table" then
		return false, "noData"
	end
	local already = entitlements[passId] == true
	if not already and not DataService.Set(player, "entitlements." .. passId, true) then
		return false, "saveFailed"
	end
	-- theme passes include paints and skins (put in the Owned tabs; the player chooses when to use them)
	if pass.grants then
		for _, id in pass.grants.paints or {} do
			if not (DataService.GetValue(player, "paints.owned." .. id) == true) then
				DataService.Set(player, "paints.owned." .. id, true)
			end
		end
		for _, id in pass.grants.skins or {} do
			if not (DataService.GetValue(player, "skins.owned." .. id) == true) then
				DataService.Set(player, "skins.owned." .. id, true)
			end
		end
	end
	-- a bundle grants every pass it includes (each grants its own paints and skins; the decor checks the individual pass)
	if pass.grants and pass.grants.passes then
		for _, includedId in pass.grants.passes do
			MonetizationService.Grant(player, includedId, true)
		end
	end
	MonetizationService.PublishCosmetics(player)
	if not already then
		Analytics.Event(player, "PassOwned", pass.price, passId)
		log.info(`{if Validate.isPlayer(player) then player.Name else "?"} owns {passId}`)
		if not silent then
			notify(player, `Thank you! {pass.name} is yours.`)
		end
	end
	return true, nil
end

-- Asks Roblox whether the player owns the pass. nil = Roblox could not answer (try again later).
local function robloxOwns(player: any, pass: any): boolean?
	local ok, owns = pcall(function()
		return market:UserOwnsGamePassAsync(player.UserId, pass.passId)
	end)
	if ok then
		return owns == true
	end
	return nil
end

-- Join-time re-check: a pass bought on another server, or before a data wipe, is restored.
function MonetizationService.CheckOwnedPasses(player: any)
	for _, pass in Config.PASSES do
		if pass.passId > 0 and not MonetizationService.Has(player, pass.id) then
			if robloxOwns(player, pass) == true then
				MonetizationService.Grant(player, pass.id, true)
			end
		end
	end
	MonetizationService.PublishCosmetics(player)
end

-- ===== Prompts (the client asks; Roblox shows the purchase window) =====

-- Returns ok, reason ("unknown", "comingSoon", "owned", "noData", "needSetPiece", "setComplete"). `ok` only means the prompt was opened.
function MonetizationService.PromptPass(player: any, key: any): (boolean, string?)
	local pass = type(key) == "string" and Config.BY_PASS[key] or nil
	if pass == nil then
		return false, "unknown"
	end
	if pass.passId <= 0 then
		return false, "comingSoon"
	end
	if type(DataService.GetValue(player, "entitlements")) ~= "table" then
		return false, "noData"
	end
	if MonetizationService.Has(player, pass.id) then
		return false, "owned"
	end
	if pass.cashLinked and MonetizationService.IsRestricted(player) then
		return false, "restricted"
	end
	-- a skin-set theme is only offered once the player owns at least 1 piece of that set (Config.Themes); with all 3 it is free,
	-- so the shortcut is not offered at all (claim it at the Paint Bar instead)
	local setTheme = Themes.bySetPass(pass.id)
	if setTheme then
		local skins = DataService.GetValue(player, "skins.owned")
		local count = Themes.setProgress(setTheme, if type(skins) == "table" then skins else {})
		if count == 0 then
			return false, "needSetPiece"
		end
		if count >= Themes.SET_PIECES_NEEDED then
			return false, "setComplete"
		end
	end
	market:PromptGamePassPurchase(player, pass.passId)
	return true, nil
end

-- ===== Skin vouchers =====

local SEEN_KEEP = 20 -- how many recent receipt ids are remembered

local function voucherState(player: any): { [string]: any }?
	local v = DataService.GetValue(player, "vouchers")
	if type(v) ~= "table" then
		return nil
	end
	local seen = {}
	if type(v.seen) == "table" then
		for _, id in v.seen do
			if type(id) == "string" then
				table.insert(seen, id)
			end
		end
	end
	local state: { [string]: any } = { seen = seen }
	for _, tier in Config.VOUCHER_TIERS do -- a tier an old save doesn't have yet counts as 0 (Relic / Mythic since 2026-12-04)
		state[tier] = math.max(0, math.floor(tonumber(v[tier]) or 0))
	end
	return state
end

-- A voucher receipt: +1 voucher of the product's tier, saved BEFORE the purchase is confirmed; the receipt id is remembered so a repeat
-- (Roblox may send one twice) never gives a second voucher. Returns true when the voucher is saved (a repeat counts as saved).
local function grantVoucher(player: any, product: any, purchaseId: any): boolean
	local state = voucherState(player)
	if state == nil or not table.find(Config.VOUCHER_TIERS, product.tier) then
		return false
	end
	local pid = tostring(purchaseId)
	if table.find(state.seen, pid) then
		return true
	end
	state[product.tier] += 1
	table.insert(state.seen, pid)
	while #state.seen > SEEN_KEEP do
		table.remove(state.seen, 1)
	end
	return DataService.Set(player, "vouchers", state)
end

-- ===== Cash packs and potions =====

local RECEIPTS_KEEP = 30 -- how many recent cash / potion purchase ids are remembered (data `receipts`)

-- Gives a cash pack's cash or a potion product's potions and saves the purchase id IN THE SAME COMMIT, so a receipt Roblox sends
-- twice never gives twice and a failed save gives nothing (Roblox retries). Returns true when saved (a repeat counts as saved).
local function grantCashOrPotion(player: any, product: any, purchaseId: any): boolean
	local seen = DataService.GetValue(player, "receipts")
	if type(seen) ~= "table" then
		return false
	end
	local pid = tostring(purchaseId)
	if table.find(seen, pid) then
		return true
	end
	local ok = DataService.CommitReward(player, function()
		if product.kind == "Cash" then
			if EconomyService == nil or not EconomyService.AddCash(player, product.cash, "Robux") then
				return false, "saveFailed"
			end
		else
			-- paid potions may go past the bag limit: a bought potion is never refused
			if PotionService == nil or not PotionService.Give(player, product.potion, product.count, true) then
				return false, "saveFailed"
			end
		end
		local list = table.clone(seen)
		table.insert(list, pid)
		while #list > RECEIPTS_KEEP do
			table.remove(list, 1)
		end
		if not DataService.Set(player, "receipts", list) then
			return false, "saveFailed"
		end
		return true
	end)
	return ok == true
end

-- Spends one voucher on a skin of that rarity. Returns ok, reason ("unknown", "notRedeemable", "owned", "noVoucher", "noData", "saveFailed").
function MonetizationService.RedeemVoucher(player: any, skinId: any): (boolean, string?)
	local skin = type(skinId) == "string" and Skins.BY_ID[skinId] or nil
	if skin == nil then
		return false, "unknown"
	end
	if skin.pass ~= nil or skin.group or not table.find(Config.VOUCHER_TIERS, skin.rarity) then -- group: the Emerald Vault set
		return false, "notRedeemable" -- theme / pass skins and the other rarities are not sold with vouchers
	end
	local state = voucherState(player)
	if state == nil or DataService.GetValue(player, "skins.owned") == nil then
		return false, "noData"
	end
	if DataService.GetValue(player, "skins.owned." .. skinId) == true then
		return false, "owned"
	end
	if state[skin.rarity] < 1 then
		return false, "noVoucher"
	end
	state[skin.rarity] -= 1
	if not DataService.Set(player, "vouchers", state) then
		return false, "saveFailed"
	end
	if not DataService.Set(player, "skins.owned." .. skinId, true) then
		state[skin.rarity] += 1 -- give the voucher back
		DataService.Set(player, "vouchers", state)
		return false, "saveFailed"
	end
	Analytics.Event(player, "VoucherRedeemed", 1, skin.rarity, skinId)
	log.info(`{if Validate.isPlayer(player) then player.Name else "?"} redeemed a {skin.rarity} voucher for {skinId}`)
	return true, nil
end

-- Gives a premium paint product's paints for good. Returns true when every paint is saved as owned (already owned counts).
local function grantPaints(player: any, product: any): boolean
	for _, id in product.paints or {} do
		if DataService.GetValue(player, "paints.owned." .. id) ~= true and not DataService.Set(player, "paints.owned." .. id, true) then
			return false
		end
	end
	return true
end

local function ownsAllPaints(player: any, product: any): boolean
	for _, id in product.paints or {} do
		if DataService.GetValue(player, "paints.owned." .. id) ~= true then
			return false
		end
	end
	return true
end

function MonetizationService.PromptProduct(player: any, key: any): (boolean, string?)
	local product = type(key) == "string" and Config.BY_PRODUCT[key] or nil
	if product == nil then
		return false, "unknown"
	end
	if product.productId <= 0 then
		return false, "comingSoon"
	end
	if product.cashLinked and MonetizationService.IsRestricted(player) then
		return false, "restricted"
	end
	if product.paints ~= nil and ownsAllPaints(player, product) then
		return false, "owned" -- never charge for paints you already have
	end
	market:PromptProductPurchase(player, product.productId)
	return true, nil
end

-- Roblox says a pass purchase window closed. Only believe it after asking Roblox who owns the pass.
function MonetizationService.OnPassPurchaseFinished(player: any, gamePassId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	for _, pass in Config.PASSES do
		if pass.passId == gamePassId then
			if robloxOwns(player, pass) == true then
				MonetizationService.Grant(player, pass.id, false)
			else
				log.warn(`purchase of {pass.id} reported but Roblox does not show it as owned yet`)
			end
			return
		end
	end
end

-- Waits until a finished save holds the grant (DataService.ConfirmSaved, docs/34 A4-1). A DataService without it (the
-- MonetizationCheck fakes) counts as saved, which is how this service behaved before.
local function confirmSaved(player: any, check: (any) -> boolean): boolean
	if type(DataService.ConfirmSaved) ~= "function" then
		return true
	end
	return DataService.ConfirmSaved(player, check) == true
end

-- Developer product receipts (the tip jar). Returns Enum.ProductPurchaseDecision. A tip gives nothing but thanks, so a repeat
-- can't hurt; the session set only stops a double thank-you. If the player isn't here, Roblox retries when they come back.
function MonetizationService.HandleReceipt(info: any): Enum.ProductPurchaseDecision
	local player = playerById(info.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _, product in Config.PRODUCTS do
		if product.productId > 0 and product.productId == info.ProductId then
			if product.kind == "Cash" or product.kind == "Potion" then
				local pid = tostring(info.PurchaseId)
				local repeatReceipt = table.find(DataService.GetValue(player, "receipts") or {}, pid) ~= nil
				if not grantCashOrPotion(player, product, info.PurchaseId) then
					return Enum.ProductPurchaseDecision.NotProcessedYet -- not saved: Roblox retries
				end
				if not repeatReceipt then
					Analytics.Event(player, if product.kind == "Cash" then "CashPackBought" else "PotionBought", product.price, product.id)
					if product.kind == "Cash" then
						notify(player, `Thank you! +${product.cash} from the {product.name}.`)
					else
						notify(player, `Thank you! {product.count}x {product.name} added to Inventory → Items.`)
					end
				end
				-- the grant is in memory; answer PurchaseGranted only once a save holding this purchase id has landed
				if not confirmSaved(player, function(saved)
					return type(saved.receipts) == "table" and table.find(saved.receipts, pid) ~= nil
				end) then
					return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries; the receipt id stops a second grant
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			if product.kind == "Voucher" then
				local pid = tostring(info.PurchaseId)
				local before = voucherState(player)
				local repeatReceipt = before ~= nil and table.find(before.seen, pid) ~= nil
				if not grantVoucher(player, product, info.PurchaseId) then
					return Enum.ProductPurchaseDecision.NotProcessedYet -- not saved: Roblox retries
				end
				if not repeatReceipt then
					Analytics.Event(player, "VoucherBought", product.price, product.id)
					notify(player, `Thank you! {product.name}: pick any {product.tier} skin at the skins stall (Vouchers tab).`)
				end
				if not confirmSaved(player, function(saved)
					return type(saved.vouchers) == "table" and type(saved.vouchers.seen) == "table" and table.find(saved.vouchers.seen, pid) ~= nil
				end) then
					return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries; vouchers.seen stops a second voucher
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			if product.paints ~= nil then
				-- a premium paint or set: save the paints BEFORE confirming (if saving fails Roblox retries); granting twice is harmless
				if not grantPaints(player, product) then
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end
				if firstThanks(player, info.PurchaseId) then
					Analytics.Event(player, "PremiumPaint", product.price, product.id)
					notify(player, `Thank you! {product.name} is yours. Find it in the Paint Bar (Owned).`)
				end
				if not confirmSaved(player, function(saved)
					local owned = type(saved.paints) == "table" and saved.paints.owned
					if type(owned) ~= "table" then
						return false
					end
					for _, id in product.paints do
						if owned[id] ~= true then
							return false
						end
					end
					return true
				end) then
					return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries; owning a paint twice is harmless
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			if firstThanks(player, info.PurchaseId) then -- a tip saves nothing, so there is nothing to wait for
				Analytics.Event(player, "TipJar", product.price, product.id)
				notify(player, `Thank you so much for supporting Dusty Finds! ({product.name})`)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet -- not one of ours: leave it for another handler / try later
end

-- ===== VIP choices (cosmetic only) =====

local function inList(list: { any }, id: any): boolean
	for _, entry in list do
		if entry.id == id then
			return true
		end
	end
	return false
end

-- Letters, digits, spaces and a little punctuation; trimmed; at most TitleMaxLength characters.
local function cleanTitle(text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local trimmed = string.gsub(text, "^%s+", "")
	trimmed = string.gsub(trimmed, "%s+$", "")
	if #trimmed == 0 or #trimmed > Config.VIP.TitleMaxLength or string.find(trimmed, "[^%w %-'!&%.]") then
		return nil
	end
	return trimmed
end

-- field: "title" | "pet" | "petColor" | "auraStyle"; value: a choice id ("" clears it). Returns ok, reason
-- ("notVip", "badField", "badValue", "badTitle", "noData", "saveFailed").
function MonetizationService.SetVip(player: any, field: any, value: any): (boolean, string?)
	if not MonetizationService.Has(player, "VIP") then
		return false, "notVip"
	end
	if type(DataService.GetValue(player, "vip")) ~= "table" then
		return false, "noData"
	end
	if type(value) ~= "string" then
		return false, "badValue"
	end
	local final = value
	if field == "pet" then
		if value ~= "" and not inList(Config.VIP.Pets, value) then
			return false, "badValue"
		end
	elseif field == "petColor" then
		if value ~= "" and not inList(Config.VIP.PetColors, value) then
			return false, "badValue"
		end
	elseif field == "auraStyle" then
		if value ~= "" and not inList(Config.VIP.AuraStyles, value) then
			return false, "badValue"
		end
	elseif field == "title" then
		if value ~= "" then
			if table.find(Config.VIP.Titles, value) then
				final = value
			else
				-- a custom title: simple characters only, then Roblox's text filter (everyone sees it, so the broadcast filter)
				local clean = cleanTitle(value)
				if clean == nil then
					return false, "badTitle"
				end
				local ok, filtered = pcall(function()
					local result = TextService:FilterStringAsync(clean, player.UserId, Enum.TextFilterContext.PublicChat)
					return result:GetNonChatStringForBroadcastAsync()
				end)
				if not ok or filtered ~= clean then
					return false, "badTitle" -- filtered or the filter is down: refuse, never show unfiltered text
				end
				final = clean
			end
		end
	else
		return false, "badField"
	end
	if not DataService.Set(player, "vip." .. field, final) then
		return false, "saveFailed"
	end
	MonetizationService.PublishCosmetics(player)
	return true, nil
end

-- ===== Shop Music Box / Custom Doorbell (cosmetic only) =====

local SHOP_SOUND = {
	music = { pass = "MusicBox", list = Sounds.MUSIC_BOX },
	doorbell = { pass = "Doorbell", list = Sounds.DOORBELLS },
}

-- kind: "music" | "doorbell"; choice: an id from Config/Sounds MUSIC_BOX / DOORBELLS, or "" for the normal one.
-- Returns ok, reason ("badField", "notOwned", "badValue", "noData", "saveFailed").
function MonetizationService.SetShopSound(player: any, kind: any, choice: any): (boolean, string?)
	local rule = type(kind) == "string" and SHOP_SOUND[kind] or nil
	if rule == nil then
		return false, "badField"
	end
	if not MonetizationService.Has(player, rule.pass) then
		return false, "notOwned"
	end
	if type(choice) ~= "string" or (choice ~= "" and Sounds.findChoice(rule.list, choice) == nil) then
		return false, "badValue"
	end
	if type(DataService.GetValue(player, "shopSounds")) ~= "table" then
		return false, "noData"
	end
	if not DataService.Set(player, "shopSounds." .. kind, choice) then
		return false, "saveFailed"
	end
	MonetizationService.PublishCosmetics(player)
	log.info(`{player.Name} shop {kind} -> {if choice == "" then "(normal)" else choice}`)
	return true, nil
end

-- ===== Rides (Roller Skates / Skateboard / Hoverboard) =====

-- passId: a "Ride" pass the player owns, or "" to step off. Sets the Player attribute DF_Ride that every client draws from
-- (RideController). Nothing is saved: you start every session on foot. Returns ok, reason ("badValue", "notOwned").
function MonetizationService.SetRide(player: any, passId: any): (boolean, string?)
	if passId == "" then
		player:SetAttribute("DF_Ride", nil)
		return true, nil
	end
	local pass = type(passId) == "string" and Config.BY_PASS[passId] or nil
	if pass == nil or pass.kind ~= "Ride" then
		return false, "badValue"
	end
	if not MonetizationService.Has(player, passId) then
		return false, "notOwned"
	end
	player:SetAttribute("DF_Ride", passId)
	return true, nil
end

local REASON_TEXT = {
	comingSoon = "That isn't available just yet. Coming soon!",
	owned = "You already have that.",
	needSetPiece = "Own any piece of that skin set (shelf, pedestal or cashier) to unlock its theme.",
	setComplete = "You own the whole set: claim that theme for free at the Paint Bar!",
	notVip = "Get VIP at the Collector's Corner to choose that.",
	notOwned = "Get that pass at the Collector's Corner to choose it.",
	badTitle = "That title can't be used. Pick a preset or a short, friendly one.",
	saveFailed = "Couldn't save that. Try again.",
	restricted = "That isn't available for your account.",
}

-- ===== Remotes and Roblox events =====

function MonetizationService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	PotionService = services.PotionService
	log.info("Init")
end

function MonetizationService.Start()
	-- Both buttons open the same Roblox modal, so they share one per-player request budget.
	Remotes.RequestPurchasePass.OnServerEvent:Connect(function(player, key, ...)
		local valid = select("#", ...) == 0 and Validate.isString(key, 96) and Config.BY_PASS[key] ~= nil
		if not RemoteGuard.allow(player, "PurchasePrompt", 1, valid) then
			return
		end
		local _, reason = MonetizationService.PromptPass(player, key)
		if reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	Remotes.RequestPurchaseProduct.OnServerEvent:Connect(function(player, key, ...)
		local valid = select("#", ...) == 0 and Validate.isString(key, 96) and Config.BY_PRODUCT[key] ~= nil
		if not RemoteGuard.allow(player, "PurchasePrompt", 1, valid) then
			return
		end
		local _, reason = MonetizationService.PromptProduct(player, key)
		if reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	Remotes.RequestRedeemVoucher.OnServerEvent:Connect(function(player, skinId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(skinId, 96) and Skins.BY_ID[skinId] ~= nil
		if not RemoteGuard.allow(player, "RequestRedeemVoucher", 2, valid) then
			return
		end
		local ok, reason = MonetizationService.RedeemVoucher(player, skinId)
		if ok then
			notify(player, `{Skins.BY_ID[skinId].name} is yours! Find it in the Owned tab.`)
		elseif reason == "noVoucher" then
			notify(player, "You don't have a voucher for that rarity.")
		elseif reason == "notRedeemable" then
			notify(player, "Vouchers work for Epic, Legendary, Relic and Mythic skins only.")
		elseif reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	Remotes.RequestSetVip.OnServerEvent:Connect(function(player, field, value, ...)
		local valid = select("#", ...) == 0 and (field == "title" or field == "pet" or field == "petColor" or field == "auraStyle") and Validate.isString(value, 96)
		if not RemoteGuard.allow(player, "RequestSetVip", 3, valid) then
			return
		end
		local _, reason = MonetizationService.SetVip(player, field, value)
		if reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	Remotes.RequestSetRide.OnServerEvent:Connect(function(player, passId, ...)
		local valid = select("#", ...) == 0 and Validate.isString(passId, 96) and (passId == "" or (Config.BY_PASS[passId] ~= nil and Config.BY_PASS[passId].kind == "Ride"))
		if not RemoteGuard.allow(player, "RequestSetRide", 3, valid) then
			return
		end
		local _, reason = MonetizationService.SetRide(player, passId)
		if reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	Remotes.RequestSetShopSound.OnServerEvent:Connect(function(player, kind, choice, ...)
		local valid = select("#", ...) == 0 and (kind == "music" or kind == "doorbell") and Validate.isString(choice, 96)
			and (choice == "" or Sounds.findChoice(SHOP_SOUND[kind].list, choice) ~= nil)
		if not RemoteGuard.allow(player, "RequestSetShopSound", 3, valid) then
			return
		end
		local _, reason = MonetizationService.SetShopSound(player, kind, choice)
		if reason and REASON_TEXT[reason] then
			notify(player, REASON_TEXT[reason])
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		MonetizationService.OnPassPurchaseFinished(player, gamePassId, wasPurchased)
	end)
	MarketplaceService.ProcessReceipt = function(info)
		return MonetizationService.HandleReceipt(info)
	end
	if DataService.OnPlayerLoaded then
		DataService.OnPlayerLoaded(function(player)
			task.spawn(MonetizationService.CheckOwnedPasses, player)
		end)
	end
	-- the paid random items policy, asked once per player as they join (the store hides cash-linked items until it is known)
	local function askPolicy(player)
		player:SetAttribute("DF_PaidRandomRestricted", true)
		task.spawn(MonetizationService.RefreshPolicy, player)
	end
	Players.PlayerAdded:Connect(askPolicy)
	for _, player in Players:GetPlayers() do
		askPolicy(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		restricted[player] = nil
		thanked[player] = nil
	end)
	log.info("Start")
end

return MonetizationService
