-- DataService.luau
-- Purpose: owns every player's saved data: loads it with ProfileStore, releases it, and is the ONLY way to read/write it.
-- Owner: Dev 1 (Ace). Depends on: ServerScriptService.Packages.ProfileStore, Shared.Remotes, Server.Lib.Validate.
-- Safe by design: no profile = no access. Reads return COPIES, writes go through Set (which re-checks that the
-- profile is still active), and a failed load kicks the player instead of ever creating a blank profile.
-- Spec: docs/03_Architecture.md §9 and §10.5. ProfileStore API checked against the installed source (see STATUS.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.Packages.ProfileStore)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Validate = require(script.Parent.Parent.Lib.Validate)

local DataService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

-- Live and test data are kept apart so testing in Studio never touches real players' data.
local STORE_NAME = if RunService:IsStudio() then "PlayerData_DEV" else "PlayerData_v1"
local LOAD_FAILED_MESSAGE = "We couldn't load your saved data. Your progress is safe. Please rejoin in a minute."
local SESSION_LOST_MESSAGE = "Your data was opened on another server. Please rejoin."
local INITIAL_STATE_TIMEOUT = 60 -- seconds a client may wait for its profile to finish loading
local MAX_VALUE_DEPTH = 8 -- deepest table we accept in Set (also stops circular tables)

-- Docs/03 §10.5 (same shape as Types.PlayerData). Changing a field changes saved data: ask the team first
-- (CLAUDE.md §6.6). Adding a field later is safe: Reconcile() fills it in for existing players.
local TEMPLATE = {
	version = 26, -- 26 (2026-12-12, Sean, docs/17): added `staff.owned` and `staff.stock` (staff bought at the jeepney stops; Reconcile fills old saves, someone already hired keeps working); 25 (2026-12-11, Ace OK, docs/17): added `staff` (temporary Restorer / Merchandiser; Reconcile fills old saves); 24 (2026-12-09, Ace OK, fresh starts): added `resetEpoch` (Reconcile fills 0); 23 (2026-12-09, Sean, potions one at a time): added `boosts.Super` (the Super Potion's own timer; Reconcile fills 0); 22 (2026-12-09, Sean, Emerald Vault group gift): added `groupVaultGift` (Reconcile fills false, so players who claimed the old group gift can claim the new extras once); 21 (2026-12-08, Sean, admin-given titles): added `titlesGiven` (Reconcile fills it for old saves); 20 (2026-12-08, Ace OK, intro docs/24): added `intro` (Reconcile fills it; migrate marks it done for players who already played); 19 (2026-12-08, Ace OK, favors docs/23): added `favors` (Reconcile fills it for old saves); 18 (2026-12-08, Sean, Ace OK, cash packs / potion products / boost passes): added `receipts` and `lastOnline` (Reconcile fills them for old saves); 17 (2026-12-08, Sean, Ace OK, playtime rewards + potions): added `playtime`, `potions`, `boosts` (Reconcile fills them for old saves); 16 (2026-12-08, Ace OK, Bayan Life docs/21): added `bayanihan` (Reconcile fills it for old saves); 15 (2026-12-07, Ace OK, notifications docs/19): added settings notifyRare / notifyEvents / notifyChatter (Reconcile fills them for old saves); 14 (2026-12-05, Sean, Ace OK, Music Box + Doorbell passes): added `shopSounds` (Reconcile fills it for old saves); 13 (2026-12-04, Ace OK, Robux Relic + Mythic vouchers): added `vouchers.Relic` and `vouchers.Mythic` (Reconcile fills them for old saves); 12 (2026-11-29, Sean, Ace OK, Don Kritiko): items may carry `mutation` (a Config/Mutations id; old items simply have none, no Reconcile needed); 11 (2026-11-29, Sean, Ace OK, tutorial 2.0): added `stats.cratesBought` and `tutorial.rewarded` (Reconcile fills them for old saves); 10 (2026-11-29, Sean, team OK, titles): added `titleChoice` and `milestonesClaimed` (Reconcile fills them for old saves); 9 (2026-11-28, Sean, group reward): added `groupRewardClaimed`; 8 (2026-11-28, Sean, daily login rewards): added `daily` (Reconcile fills it for old saves); 7 (2026-11-27, decor unequip): added `decorHidden` (Reconcile fills it for old saves); 6 (2026-11-26, Ace OK, Robux skin vouchers): added `vouchers`; 5 (2026-11-26, Ace OK, docs/12 trim + accent paints): added `paints.trim` and `paints.accent` (ProfileStore Reconcile fills them for old saves); 2 (2026-11-25): added `layout`; 3 (2026-11-25, Ace OK, docs/12 Stage 2): added `paints`, `wishlist`, `entitlements`, `vip`; 4 (2026-11-25, Ace OK with the Saved Layouts pass): added `layoutSlots`
	cash = 100,
	favors = { day = 0, done = 0, active = "", house = 0 }, -- v19: neighbour favors (FavorService); day = os.time() // 86400
	xp = 0,
	level = 1,
	inventory = {}, -- [uid] = ItemInstance
	upgrades = {}, -- [upgradeId] = level owned
	collection = {}, -- [itemId] = { found, bestStars, golden }
	likes = { received = 0, givenToday = {}, rewardedToday = 0, day = 0 },
	stats = { restored = 0, sold = 0, earned = 0, playSeconds = 0, cratesBought = 0 }, -- cratesBought: crates bought with cash (tutorial step 5)
	timers = { lastFreeDelivery = 0 },
	tutorial = { step = 0, done = false, rewarded = false }, -- rewarded: the finish reward was paid (only once)
	-- v20 (2026-12-08, Ace OK, docs/24): the new-player intro "The Last Lantern" (IntroService). beat = the last beat the server
	-- accepted (0 = not started), lanternGiven = the LastLantern item was handed over (only once), done = never show it again.
	intro = { done = false, beat = 0, lanternGiven = false },
	-- autoSell<Rarity> (Sean, Ace OK 2026-11-25): Config.Economy.AutoSellRarities, all OFF; Reconcile adds them to old saves.
	settings = {
		music = true, sfx = true, reduceEffects = false, announcements = true, notifyRare = true, notifyEvents = true, notifyChatter = true,
		shopClosed = false, -- Ace 2026-12-09: true = no new customers
		autoSellCommon = false, autoSellUncommon = false, autoSellRare = false, autoSellEpic = false,
	},
	-- shelf / pedestal skins (Sean, Ace OK 2026-11-24; SkinService): owned = { [skinId] = true }; shelf / pedestal =
	-- the skin id in use, "" = the classic look. Old saves get this from Reconcile().
	-- cashier = the cash counter's skin (Sean, Ace OK 2026-11-24); Reconcile adds it to saves that already have skins.
	-- edit mode (LayoutService): layout[pieceId] = { x, z, rot, floor } in plot-local studs for MOVED shelves / pedestals only; empty = default shop.
	layout = {},
	skins = { owned = {}, shelf = "", pedestal = "", cashier = "" },
	-- wall / floor paints (PaintService): owned = { [paintId] = true }; wall / floor = the paint id in use, "" = original.
	paints = { owned = {}, wall = "", floor = "", trim = "", accent = "" }, -- v5 (2026-11-26, Ace OK): trim and accent
	-- skins the player pinned to be told about when they are in stock: { [skinId] = true }, at most 5 (SkinService). Notify only.
	wishlist = {},
	-- passes owned: { [passId] = true }. Written ONLY by the server after a MarketplaceService check (not built yet, Stage 5).
	entitlements = {},
	-- Robux skin vouchers (2026-11-26, Ace OK, data v6): how many you hold per tier, and the last receipt ids so a repeated receipt never gives twice
	vouchers = { Epic = 0, Legendary = 0, Relic = 0, Mythic = 0, seen = {} }, -- Relic + Mythic 2026-12-04 (Ace OK; Reconcile fills old saves)
	-- VIP cosmetic choices (not built yet, Stage 5): cosmetic only, never cash, XP, speed or odds.
	vip = { title = "", pet = "", petColor = "", auraStyle = "" },
	-- v14 (2026-12-05, Sean, Ace OK): the Shop Music Box / Custom Doorbell picks (Config/Sounds MUSIC_BOX / DOORBELLS ids, "" = the
	-- normal music / classic bell). Written only by MonetizationService.SetShopSound after it checks the pass.
	shopSounds = { music = "", doorbell = "" },
	-- saved shop layouts (Saved Layouts pass 3 slots, VIP +1; LayoutService.SaveSlot / LoadSlot): layoutSlots["1"] = a copy of `layout`
	-- (same shape: { [pieceId] = { x, z, rot, floor } }); string keys "1".."4". Empty until the player saves one.
	layoutSlots = {},
	-- decor the player UNEQUIPPED (2026-11-27): { [upgradeId] = true }. The piece stays bought (rating keeps
	-- counting it); only the models in the shop are hidden (PlotService.applyDecor). Reequipping removes the key.
	decorHidden = {},
	-- daily login rewards (2026-11-28, Sean; DailyRewardService + Shared.Daily): lastDay = reward day number of the last claim
	-- (whole UTC days since 1970, 0 = never), streak = the day of the week claimed then (1..7, 0 = never). Missed day = Day 1.
	daily = { lastDay = 0, streak = 0 },
	-- community group reward taken (2026-11-28, Sean; GroupRewardService): once per account. Reconcile gives old saves false.
	groupRewardClaimed = false,
	groupVaultGift = false, -- v22: the Emerald Vault gift (or its top-up for old claimers) was given
	-- Restorer titles (v10, 2026-11-29, Sean, team OK; ProgressionService + Config/Titles): the title id the player picked to
	-- wear ("" = Auto, the newest one), and the milestone boxes already taken: { ["20"] = true, ... } (string keys).
	titleChoice = "",
	milestonesClaimed = {},
	-- titles an admin gave this player (v21, 2026-12-08, Sean; AdminService /title, Shared/Titles.Owns): { [titleId] = true }.
	-- They count as owned until an admin takes them back (/untitle). Locked titles (Founder, The Architect) can't be given.
	titlesGiven = {},
	-- Bayanihan Drive (v16, 2026-12-08, Ace OK, docs/21 section 3.4; BayanihanService): season = the Config.Bayanihan.SeasonKey these points
	-- belong to ("" = none yet; a new season starts again at 0), points = given this season, day / today = UTC day number and the points
	-- counted that day (DailyPointCap), claimed = { [milestoneId] = true }.
	bayanihan = { season = "", points = 0, day = 0, today = 0, claimed = {} },
	-- Playtime rewards (v17, 2026-12-08, Sean, Ace OK; PlaytimeService + Shared.PlaytimeRules + Config.Playtime): day = the UTC day
	-- number these seconds belong to (another day = start again at 0), seconds = played that day, claimed = { ["<index>"] = true }.
	playtime = { day = 0, seconds = 0, claimed = {} },
	-- Boost potions (v17; PotionService + Config.Potions): how many of each potion are in the bag (earned only, never Robux)...
	potions = { Money = 0, Xp = 0, Super = 0 },
	-- ...and the seconds left on each boost (they only run while the player is online).
	boosts = { Money = 0, Xp = 0, Super = 0 },
	-- v18 (2026-12-08, Sean, Ace OK): the last purchase ids of cash packs and potion products (MonetizationService saves one in the
	-- same commit as the cash / potions, so a receipt Roblox sends twice never gives twice). Server only, never sent to the client.
	receipts = {},
	-- v18: os.time() when the player last left (set as the session ends). Offline Earnings (Stage C) reads it on the next join.
	lastOnline = 0,
	-- v25 (2026-12-11, Ace OK, docs/17; StaffService + Config.Staff): the staff AT WORK. rarity "" = nobody in that role; shiftsLeft counts
	-- down 3 -> 0 (then they leave); secondsIntoShift = online seconds in the current shift (saved every ~30 s, never while offline).
	staff = {
		restorer = { rarity = "", shiftsLeft = 0, secondsIntoShift = 0 },
		merchandiser = { rarity = "", shiftsLeft = 0, secondsIntoShift = 0 },
		-- v26 (2026-12-12): bought and waiting to be equipped. [id] = { role, rarity, shiftsLeft, boughtAt }
		owned = {},
		stock = { id = 0, bought = {} }, -- which places of the current jeepney stop stock this player already bought: bought["1"] = true
	},
	resetEpoch = 0, -- v24: the game-wide fresh start this save has had (DataService.ResetEveryone)
}

local store = nil
local profiles = {} -- [Player] = Profile (only while loaded and active)
local loading = {} -- [Player] = true while a load is in progress (stops double loads)
local releasing = {} -- [Player] = true while WE end their session on purpose (so it isn't treated as a lost session)
local removed = {} -- [Player] = true once PlayerRemoving fired (Parent can still be Players then, so Parent alone isn't enough)
local snapshotExtras = {} -- [key] = function(player) -> value, added to GetInitialState
local loadedCallbacks = {} -- functions(player) called right after a profile loads
local releasingCallbacks = {} -- functions(player) called just before a profile is released

local function log(...)
	if DEBUG then
		print("[DataService]", ...)
	end
end

-- Plain-table copy, so callers never share tables with the live saved data.
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

-- True if `value` can be saved by ProfileStore: strings, booleans, finite numbers, and plain tables of those.
-- A table must be either all string keys, or a gap-free list 1..n (ProfileStore errors on anything else, and a
-- failing save is retried forever, so we refuse bad values up front).
local function isStorable(value: any, depth: number): boolean
	local kind = type(value)
	if kind == "string" or kind == "boolean" then
		return true
	elseif kind == "number" then
		return value == value and value ~= math.huge and value ~= -math.huge -- no NaN or infinity
	elseif kind ~= "table" or depth > MAX_VALUE_DEPTH then
		return false -- Instances, functions, userdata, or too deep / circular
	end

	local count, stringKeys, numberKeys = 0, 0, 0
	for k, v in value do
		count += 1
		if type(k) == "string" then
			stringKeys += 1
		elseif type(k) == "number" then
			numberKeys += 1
		else
			return false
		end
		if not isStorable(v, depth + 1) then
			return false
		end
	end
	if stringKeys > 0 and numberKeys > 0 then
		return false -- mixed table
	end
	if numberKeys > 0 and numberKeys ~= #value then
		return false -- gaps or non-integer keys in a list
	end
	return count == stringKeys + numberKeys
end

-- Placeholder for future data-version upgrades. Add one `if data.version < N` block per change.
local function migrate(data)
	-- v20 intro: Reconcile just gave old saves `intro.done = false`, but players who already played must never see the
	-- new-player intro (docs/24 section 3). "Already played" = finished the tutorial or restored anything.
	if (tonumber(data.version) or 0) < 20 and type(data.intro) == "table" then
		local tutorialDone = type(data.tutorial) == "table" and data.tutorial.done == true
		local restored = type(data.stats) == "table" and (tonumber(data.stats.restored) or 0) > 0
		if tutorialDone or restored then
			data.intro.done = true
		end
	end
	if data.version < TEMPLATE.version then
		data.version = TEMPLATE.version
	end
	-- Intro movie cut (Ace OK 2026-12-12, docs/24): once the intro is done the Last Lantern lives on the plaza pedestal, not
	-- in the bag. It stays only as Collection #001. Runs on every load (no version needed): it fixes old saves and is a
	-- no-op afterwards. A player still in the intro keeps it (they restore it at Lola's stall).
	if type(data.intro) == "table" and data.intro.done == true and type(data.inventory) == "table" then
		for uid, item in data.inventory do
			if type(item) == "table" and item.itemId == "LastLantern" then
				if type(data.collection) == "table" and data.collection.LastLantern == nil then
					data.collection.LastLantern = { found = true, bestStars = tonumber(item.stars) or 3, golden = false }
				end
				data.inventory[uid] = nil
			end
		end
	end
	-- Items that were removed from Config (the item-mix change, 2026-11-16) must not stay in an old profile: every service
	-- looks items up in Config and would error on an unknown id. Drops them quietly (a few test profiles only; no live players yet).
	local Items = require(ReplicatedStorage.Shared.Config.Items)
	if type(data.inventory) == "table" then
		for uid, item in data.inventory do
			if type(item) ~= "table" or Items[item.itemId] == nil then
				data.inventory[uid] = nil
			end
		end
	end
	if type(data.collection) == "table" then
		for itemId in data.collection do
			if Items[itemId] == nil then
				data.collection[itemId] = nil
			end
		end
	end
end

-- Run every callback in a list. One broken service must not stop the others, so each runs inside pcall.
-- ===== fresh starts (Ace 2026-12-09): /reset one player, /resetall everyone (also offline, on their next join) =====
-- Kept: settings and everything bought with Robux or given by an admin. The group gift is not given twice.
local KEEP = { "settings", "entitlements", "vouchers", "vip", "shopSounds", "receipts", "titlesGiven", "groupRewardClaimed",
	"groupVaultGift", "potions", "boosts" }
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
local RESET_STORE = if RunService:IsStudio() then "GameReset_DEV" else "GameReset_v1"
local RESET_TOPIC = "DF_GameReset"
local globalEpoch: number? = nil -- nil = not read yet, -1 = could not read (no reset this session)
local resetCallbacks = {}

local function freshData(old: any, epoch: number): any
	local fresh = deepCopy(TEMPLATE)
	for _, key in KEEP do
		if old[key] ~= nil then
			fresh[key] = deepCopy(old[key])
		end
	end
	-- a theme pass keeps the paints and skins it includes
	for passId, owned in fresh.entitlements do
		local pass = Monetization.BY_PASS[passId]
		if owned == true and pass and pass.grants then
			for _, id in pass.grants.paints or {} do
				fresh.paints.owned[id] = true
			end
			for _, id in pass.grants.skins or {} do
				fresh.skins.owned[id] = true
			end
		end
	end
	fresh.resetEpoch = epoch
	return fresh
end

local function hadProgress(data: any): boolean
	return (tonumber(data.level) or 1) > 1 or (type(data.stats) == "table" and (tonumber(data.stats.restored) or 0) > 0)
end

local function fire(callbacks: { (Player) -> () }, player: Player)
	for _, callback in callbacks do
		local ok, err = pcall(callback, player)
		if not ok then
			warn("[DataService] a callback errored:", err)
		end
	end
end

-- Returns the profile only if this player's profile is loaded AND still active.
local function activeProfile(player: any)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile
end

-- Studio only: ServerStorage attribute DevProfileSlot (a short word like "fresh") loads a SEPARATE dev profile, so a
-- teammate can play as a brand-new player (intro, tutorial) without wiping their normal Studio progress. Remove the
-- attribute to get the normal Studio profile back. Never used in the live game (the key there never changes).
local function profileKey(player: Player): string
	local key = "Player_" .. player.UserId
	if RunService:IsStudio() then
		local slot = game:GetService("ServerStorage"):GetAttribute("DevProfileSlot")
		if type(slot) == "string" and slot ~= "" then
			warn(`[DataService] Studio test profile slot "{slot}" for {player.Name} (remove ServerStorage.DevProfileSlot for your normal save)`)
			return key .. "_" .. string.sub(slot, 1, 20)
		end
	end
	return key
end

local function loadPlayer(player: Player)
	local key = profileKey(player)
	-- Cancel: stop waiting for the session if the player already left.
	-- pcall: StartSessionAsync throws on some problems (e.g. "already loaded in this session"); a throw must end in a
	-- kick, never in a player stuck with no data.
	local ok, result = pcall(function()
		return store:StartSessionAsync(key, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
	end)
	local profile = if ok then result else nil

	if profile == nil then
		-- Never create a blank profile here: that could overwrite the player's real saved data later.
		if not ok then
			warn("[DataService] StartSessionAsync errored for", player.Name, ":", result)
		end
		if player.Parent == Players and not removed[player] then
			warn("[DataService] could not start a data session for", player.Name, "- kicking, nothing was changed")
			player:Kick(LOAD_FAILED_MESSAGE)
		end
		return
	end

	-- Player left while we were loading: release the profile so it saves and unlocks. `removed` covers the moment
	-- between PlayerRemoving firing and Parent becoming nil; without it we would keep a profile (and its session
	-- lock) for a player who is already gone.
	if removed[player] or player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profile:Reconcile() -- fill in any fields added to the template since this player last played
	migrate(profile.Data)
	local waited = os.clock()
	while globalEpoch == nil and os.clock() - waited < 15 do
		task.wait(0.2)
	end
	local freshStart = false
	if globalEpoch and globalEpoch > (tonumber(profile.Data.resetEpoch) or 0) then
		freshStart = hadProgress(profile.Data)
		local fresh = freshData(profile.Data, globalEpoch)
		for key in profile.Data do
			profile.Data[key] = nil
		end
		for key, value in fresh do
			profile.Data[key] = value
		end
		log(`fresh start for {player.Name} (reset {globalEpoch})`)
	end

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if releasing[player] then
			releasing[player] = nil -- we ended it ourselves (player leaving): nothing to kick
			return
		end
		if player.Parent == Players then
			-- Another server took the profile: don't let the player keep playing with data that won't save.
			warn("[DataService] session for", player.Name, "ended while they were still in the game - kicking")
			player:Kick(SESSION_LOST_MESSAGE)
		end
	end)

	profiles[player] = profile
	log(`profile loaded for {player.Name}: cash={profile.Data.cash} level={profile.Data.level}`)
	fire(loadedCallbacks, player)
	if freshStart then
		task.delay(6, function()
			if player.Parent == Players then
				Remotes.Notify:FireClient(player, "Good", "✨ The shop has had a fresh start! Everyone begins again. Your Robux purchases are safe.")
			end
		end)
	end
end

local function onPlayerAdded(player: Player)
	if loading[player] or profiles[player] then
		return -- already loading or loaded (Start's catch-up loop and PlayerAdded can both see the same player)
	end
	loading[player] = true
	-- Safety net: any unexpected error in loading must still clear `loading` and not leave the player without data.
	local ok, err = pcall(loadPlayer, player)
	loading[player] = nil
	local wasRemoved = removed[player]
	removed[player] = nil -- this load is over, so nothing else needs the flag (onPlayerRemoving left it for us)
	if not ok then
		warn("[DataService] loading failed for", player.Name, ":", err)
		if profiles[player] == nil and player.Parent == Players and not wasRemoved then
			player:Kick(LOAD_FAILED_MESSAGE)
		end
	end
end

local function onPlayerRemoving(player: Player)
	removed[player] = true -- first thing: an in-flight load checks this before registering its profile
	local profile = profiles[player]
	if profile then
		fire(releasingCallbacks, player) -- services can read the data one last time
		profile.Data.lastOnline = os.time() -- v18: when they left (saved with the session end below)
		releasing[player] = true -- tells OnSessionEnd this is a normal release, not a lost session
		profile:EndSession() -- saves, then triggers OnSessionEnd, which clears profiles[player]
		log("session ended for", player.Name)
	end
	releasing[player] = nil
	if not loading[player] then
		removed[player] = nil -- no load in flight; if one is, onPlayerAdded clears the flag when it finishes
	end
	loading[player] = nil
end

local rewardDrafts = {}

local function rewardDraft(player: Player)
	local draft = rewardDrafts[coroutine.running()]
	return if draft and draft.player == player then draft else nil
end

function DataService.IsPreparingReward(player: Player): boolean
	return rewardDraft(player) ~= nil
end

function DataService.AfterRewardCommit(player: Player, effect: () -> ())
	local draft = rewardDraft(player)
	if draft then table.insert(draft.effects, effect) else effect() end
end

-- ===== Public API for other services (server only) =====

-- True once this player's profile is loaded and active.
function DataService.IsLoaded(player: Player): boolean
	return activeProfile(player) ~= nil
end

-- A read-only COPY of all the player's data, or nil if the profile isn't loaded. Changing the copy changes nothing:
-- use DataService.Set to write.
function DataService.Get(player: Player)
	local profile = activeProfile(player)
	if profile == nil then
		return nil
	end
	local draft = rewardDraft(player)
	return deepCopy(if draft then draft.data else profile.Data)
end

-- A copy of one value by path, e.g. GetValue(player, "cash") or GetValue(player, "upgrades.CleaningBrush").
-- Returns nil if the profile isn't loaded or the path doesn't exist.
function DataService.GetValue(player: Player, path: string): any
	local profile = activeProfile(player)
	if profile == nil or type(path) ~= "string" or path == "" then
		return nil
	end
	local draft = rewardDraft(player)
	local node: any = if draft then draft.data else profile.Data
	for _, part in string.split(path, ".") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[part]
	end
	return deepCopy(node)
end

-- Client wire schema. Empty records are presence-only (saved layout slots).
-- MAP explicitly allows data-defined string keys; fixed records reject unlisted children.
local MAP = {}
local CLIENT = {
	cash = true, xp = true, level = true, rating = true,
	groupRewardClaimed = true, groupVaultGift = true, titleChoice = true,
	inventory = { [MAP] = {
		uid = true, itemId = true, state = true, golden = true, stars = true, slot = true,
		stepIndex = true, mutation = true, crateId = true, boxId = true, acquiredAt = true,
		condition = true,
	} },
	upgrades = { [MAP] = true },
	collection = { [MAP] = { found = true, bestStars = true, golden = true } },
	likes = { day = true, givenToday = { [MAP] = true } },
	stats = { restored = true, sold = true, earned = true, cratesBought = true },
	timers = { lastFreeDelivery = true },
	daily = { lastDay = true, streak = true },
	tutorial = { step = true, done = true },
	intro = { done = true, beat = true, lanternGiven = true },
	settings = {
		music = true, sfx = true, reduceEffects = true, announcements = true, notifyRare = true, notifyEvents = true, notifyChatter = true,
		autoSellCommon = true, autoSellUncommon = true, autoSellRare = true, autoSellEpic = true,
	},
	skins = { owned = { [MAP] = true }, shelf = true, pedestal = true, cashier = true },
	paints = { owned = { [MAP] = true }, wall = true, floor = true, trim = true, accent = true },
	entitlements = { [MAP] = true },
	vouchers = { Epic = true, Legendary = true, Relic = true, Mythic = true },
	vip = { title = true, pet = true, petColor = true, auraStyle = true },
	shopSounds = { music = true, doorbell = true },
	layoutSlots = { ['1'] = {}, ['2'] = {}, ['3'] = {}, ['4'] = {} }, decorHidden = { [MAP] = true }, milestonesClaimed = { [MAP] = true },
	titlesGiven = { [MAP] = true },
	bayanihan = { season = true, points = true, day = true, today = true, claimed = { [MAP] = true } },
	playtime = { day = true, seconds = true, claimed = { [MAP] = true } },
	potions = { Money = true, Xp = true, Super = true },
	boosts = { Money = true, Xp = true, Super = true },
	favors = { day = true, done = true, active = true, house = true },
	staff = { restorer = { rarity = true, shiftsLeft = true, secondsIntoShift = true }, merchandiser = { rarity = true, shiftsLeft = true, secondsIntoShift = true },
		owned = { [MAP] = { role = true, rarity = true, shiftsLeft = true, boughtAt = true } }, stock = { id = true, bought = { [MAP] = true } } },
}
local warnedMissingClientRoots = {}

local function childRule(rule: any, key: any): any
	if type(rule) == "table" and type(key) == "string" then
		return rule[key] or rule[MAP]
	end
	return nil
end

local function project(rule: any, value: any): any
	if rule == true then
		local kind = type(value)
		return if kind == "boolean" or kind == "string" or kind == "number" then value else nil
	end
	if type(rule) ~= "table" or type(value) ~= "table" then
		return nil
	end
	local copy = {}
	for key, field in value do
		local child = childRule(rule, key)
		if child then copy[key] = project(child, field) end
	end
	return copy
end

local function clientSnapshot(data: any): any
	local snapshot = project(CLIENT, data)
	for key, rule in CLIENT do
		if snapshot[key] == nil then
			if DEBUG and not warnedMissingClientRoots[key] then
				warnedMissingClientRoots[key] = true
				warn("[DataService] Client snapshot missing field: " .. key)
			end
			snapshot[key] = project(rule, TEMPLATE[key])
		end
	end
	return snapshot
end

local function sendClientDelta(player: Player, path: string, value: any)
	local rule: any = CLIENT
	for _, key in string.split(path, ".") do
		rule = childRule(rule, key)
		if rule == nil then return end
	end
	local sanitized = project(rule, value)
	if value == nil or sanitized ~= nil then
		Remotes.StateChanged:FireClient(player, path, sanitized)
	end
end

-- Set one value by path, e.g. Set(player, "cash", 150) or Set(player, "upgrades.CleaningBrush", 1), then push the
-- change to that player's client. Returns true if it was saved into the profile, false if it was refused:
--   - profile not loaded / already released    - path's first part isn't a field of the template (or is `version`)
--   - value can't be saved (NaN, Instance...)   - value type differs from the existing value (e.g. cash = "abc")
--   - nil on a top-level field (nil is allowed deeper down, to remove e.g. one inventory item)
function DataService.Set(player: Player, path: string, value: any): boolean
	local profile = activeProfile(player)
	if profile == nil or type(path) ~= "string" or path == "" then
		return false
	end

	local parts = string.split(path, ".")
	local root = parts[1]
	if root == "version" or TEMPLATE[root] == nil then
		warn("[DataService] Set refused: unknown or protected field", path)
		return false
	end
	if value == nil and #parts == 1 then
		warn("[DataService] Set refused: can't delete top-level field", path)
		return false
	end
	if value ~= nil and not isStorable(value, 1) then
		warn("[DataService] Set refused: value can't be saved at", path)
		return false
	end

	local draft = rewardDraft(player)
	local node = if draft then draft.data else profile.Data
	for i = 1, #parts - 1 do
		local nextNode = node[parts[i]]
		if type(nextNode) ~= "table" then
			warn("[DataService] Set refused: bad path", path)
			return false
		end
		node = nextNode
	end

	local lastKey = parts[#parts]
	local old = node[lastKey]
	if old ~= nil and value ~= nil and type(old) ~= type(value) then
		warn(`[DataService] Set refused: {path} is a {type(old)}, got a {type(value)}`)
		return false
	end

	node[lastKey] = deepCopy(value) -- store our own copy so the caller can't keep editing it
	if draft then
		draft.roots[root] = true
		table.insert(draft.deltas, { path, deepCopy(value) })
	else
		sendClientDelta(player, path, value)
	end
	return true
end

-- Prepare and validate together. ProfileStore later persists the same in-memory state.
function DataService.CommitReward(player: Player, prepare)
	local profile = activeProfile(player)
	if profile == nil or rewardDrafts[coroutine.running()] then return false, "saveFailed", nil end
	local draft = {player = player, data = deepCopy(profile.Data), roots = {}, deltas = {}, effects = {}}
	local worker = coroutine.create(prepare)
	rewardDrafts[worker] = draft
	local ok, accepted, reason, result = coroutine.resume(worker)
	rewardDrafts[worker] = nil
	if coroutine.status(worker) ~= "dead" then
		coroutine.close(worker)
		return false, "saveFailed", nil
	end
	if not ok or activeProfile(player) ~= profile then return false, "saveFailed", nil end
	if accepted ~= true then return false, reason, result end
	for root in draft.roots do profile.Data[root] = draft.data[root] end
	for _, delta in draft.deltas do sendClientDelta(player, delta[1], delta[2]) end
	for _, effect in draft.effects do
		if not pcall(effect) then warn("[DataService] Reward notification failed") end
	end
	return true, reason, result
end

-- ===== Robux receipts: wait until the grant is really saved (docs/34 A4-1, Ace 2026-12-11) =====
-- ProcessReceipt may only answer PurchaseGranted once the grant is in the DataStore, not just in server memory: if the
-- server crashed in between, Roblox would have charged and the grant would be gone. ConfirmSaved asks ProfileStore to save
-- now (profile:Save()) and waits for a finished save (profile.OnAfterSave) whose data passes `check`. False when the save
-- doesn't land within `timeout` seconds, the player leaves or the session ends: the caller answers NotProcessedYet and
-- Roblox retries the receipt later (the grant itself is idempotent by purchase id).
-- Leftover risk: a save that was already running when the grant was made can count if ProfileStore hands OnAfterSave the
-- live Data table; that window is a fraction of a second.
local CONFIRM_TIMEOUT = 20
local confirmFailForTesting = false -- DevTools "receiptSaveFail" (Studio only): every confirm fails, as if the save never landed

function DataService.ConfirmSaved(player: Player, check: (any) -> boolean, timeout: number?): boolean
	local profile = activeProfile(player)
	if profile == nil then
		return false
	end
	if confirmFailForTesting then
		warn("[DataService] receipt save confirm: simulated failure (DevTools receiptSaveFail)")
		return false
	end
	local function passes(saved: any): boolean
		if type(saved) ~= "table" then
			return false
		end
		local ok, result = pcall(check, saved)
		return ok and result == true
	end
	local done = false
	local okConnect, connection = pcall(function()
		return profile.OnAfterSave:Connect(function(saved)
			if passes(saved) then
				done = true
			end
		end)
	end)
	if not okConnect then
		-- the installed ProfileStore has no OnAfterSave: keep the old behaviour (grant in memory) rather than block purchases
		warn("[DataService] ProfileStore has no OnAfterSave; can't confirm a receipt's save")
		return true
	end
	if not pcall(function()
		profile:Save()
	end) then
		warn("[DataService] profile:Save() failed for a receipt")
	end
	local deadline = os.clock() + (timeout or CONFIRM_TIMEOUT)
	while not done and os.clock() < deadline and activeProfile(player) == profile do
		task.wait(0.25)
	end
	pcall(function()
		connection:Disconnect()
	end)
	if not done then
		warn("[DataService] a receipt's save was not confirmed (timed out, or the player left)")
	end
	return done
end

-- Studio only: makes every ConfirmSaved fail, to test that receipts are retried and never granted twice.
function DataService.SetReceiptSaveFailForTesting(on: boolean)
	if RunService:IsStudio() then
		confirmFailForTesting = on == true
	end
end

-- Validate every field before changing cash or ownership on the active profile.
function DataService.CommitThemePurchase(player: Player, ids: { string }, price: number): (number?, string?)
	local profile = activeProfile(player)
	if not profile or not Validate.isInteger(price, 0, 9007199254740991) then
		return nil, "saveFailed"
	end
	local data = profile.Data
	local owned = type(data.paints) == "table" and data.paints.owned
	if type(owned) ~= "table" or not Validate.isInteger(data.cash, 0, 9007199254740991) then
		return nil, "saveFailed"
	end
	local grants = {}
	for _, id in ids do
		if type(id) ~= "string" or id == "" or string.find(id, ".", 1, true)
			or (owned[id] ~= nil and type(owned[id]) ~= "boolean") then
			return nil, "saveFailed"
		end
		if owned[id] ~= true then
			grants[id] = true
		end
	end
	if next(grants) == nil then
		return nil, "owned"
	end
	if data.cash < price then
		return nil, "cash"
	end
	local balance = data.cash - price
	data.cash = balance
	for id in grants do
		owned[id] = true
	end
	if price > 0 then
		sendClientDelta(player, "cash", balance)
	end
	for _, id in ids do
		if grants[id] then
			sendClientDelta(player, "paints.owned." .. id, true)
		end
	end
	return balance, nil
end

-- Commit the validated item removals and payout to the same active profile without yielding.
-- expected is a server-owned snapshot keyed by UID. Recheck the live record before touching it.
function DataService.CommitItemPayout(player: Player, expected: { [string]: any }, amount: number, sale: boolean): number?
	local profile = activeProfile(player)
	if profile == nil or not Validate.isInteger(amount, 1) or next(expected) == nil then
		return nil
	end
	local data = profile.Data
	local cash, inventory, stats = data.cash, data.inventory, data.stats
	if not Validate.isInteger(cash, 0) or type(inventory) ~= "table" or type(stats) ~= "table" then
		return nil
	end
	local newCash = cash + amount
	local previousSold, previousEarned = stats.sold or 0, stats.earned or 0
	if sale and (not Validate.isInteger(previousSold, 0) or not Validate.isInteger(previousEarned, 0)) then
		return nil
	end
	local sold = if sale then previousSold + 1 else 0
	local earned = if sale then previousEarned + amount else 0
	if not Validate.isInteger(newCash, 1, 9007199254740991)
		or (sale and (not Validate.isInteger(sold, 1, 9007199254740991) or not Validate.isInteger(earned, 1, 9007199254740991))) then
		return nil
	end
	for uid, previous in expected do
		local item = inventory[uid]
		if item == nil or item.state ~= previous.state or item.itemId ~= previous.itemId
			or item.stars ~= previous.stars or item.golden ~= previous.golden
			or item.mutation ~= previous.mutation or item.slot ~= previous.slot then
			return nil
		end
	end

	for uid in expected do
		inventory[uid] = nil
	end
	data.cash = newCash
	if sale then
		stats.sold = sold
		stats.earned = earned
	end

	-- Replication follows the complete mutation, even if a client reads state immediately.
	for uid in expected do
		DataService.Push(player, "inventory." .. uid, nil)
	end
	DataService.Push(player, "cash", newCash)
	if sale then
		DataService.Push(player, "stats.earned", earned)
		DataService.Push(player, "stats.sold", sold)
	end
	return newCash
end

-- Sends a value to the client that is NOT saved data (e.g. the shop rating, worked out by another service).
function DataService.Push(player: Player, path: string, value: any)
	if Validate.isPlayer(player) then
		sendClientDelta(player, path, value)
	end
end

-- Adds a derived (not saved) value to the first snapshot a client gets, e.g. "rating". fn(player) -> value.
function DataService.AddSnapshotExtra(key: string, fn: (Player) -> any)
	snapshotExtras[key] = fn
end

-- A fresh copy of the default player data. Only DevTools uses it (to reset a Studio test profile).
-- Resets one loaded player's progress live (each field is pushed to their client). Then runs the OnReset callbacks.
function DataService.ResetProgress(player: Player): boolean
	local profile = activeProfile(player)
	if profile == nil then
		return false
	end
	local fresh = freshData(profile.Data, math.max(globalEpoch or 0, tonumber(profile.Data.resetEpoch) or 0))
	for field, value in fresh do
		if field ~= "version" and not DataService.Set(player, field, value) then
			return false
		end
	end
	fire(resetCallbacks, player)
	return true
end

-- callback(player) after a live reset (PlotService refresh, a message): registered by AdminService.
function DataService.OnReset(callback: (Player) -> ())
	table.insert(resetCallbacks, callback)
end

local function adoptEpoch(epoch: number)
	if globalEpoch ~= nil and globalEpoch >= epoch then
		return
	end
	globalEpoch = epoch
	for player, profile in profiles do
		if (tonumber(profile.Data.resetEpoch) or 0) < epoch then
			DataService.ResetProgress(player)
		end
	end
end

-- Everyone starts again: saves a new reset number, tells every server. Offline players reset when they next join.
-- Yields. Returns ok, the new reset number or an error text.
function DataService.ResetEveryone(): (boolean, any)
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(RESET_STORE):UpdateAsync("epoch", function(old)
			return (tonumber(old) or 0) + 1
		end)
	end)
	if not ok or type(result) ~= "number" then
		return false, tostring(result)
	end
	adoptEpoch(result)
	pcall(MessagingService.PublishAsync, MessagingService, RESET_TOPIC, result)
	return true, result
end

function DataService.GetTemplate()
	return deepCopy(TEMPLATE)
end

-- Call `callback(player)` once a player's profile is loaded (also for players already loaded).
-- Services that need data at join (e.g. PlotService) should wait for this instead of polling.
function DataService.OnPlayerLoaded(callback: (Player) -> ())
	table.insert(loadedCallbacks, callback)
	for player in profiles do
		if DataService.IsLoaded(player) then
			task.spawn(callback, player)
		end
	end
end

-- Call `callback(player)` just before a player's profile is released (data is still readable inside it).
function DataService.OnPlayerReleasing(callback: (Player) -> ())
	table.insert(releasingCallbacks, callback)
end

function DataService.Init(_services)
	store = ProfileStore.New(STORE_NAME, TEMPLATE)
	log(`Init, store = {STORE_NAME}`)
end

function DataService.Start()
	task.spawn(function()
		local ok, value = pcall(function()
			return DataStoreService:GetDataStore(RESET_STORE):GetAsync("epoch")
		end)
		if ok then
			globalEpoch = tonumber(value) or 0
		else
			globalEpoch = -1
			warn("[DataService] could not read the fresh-start number; no reset this session:", tostring(value))
		end
	end)
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(RESET_TOPIC, function(message)
				if type(message.Data) == "number" then
					adoptEpoch(message.Data)
				end
			end)
		end)
	end)
	-- ProfileStore reports problems through these signals. Saving keeps retrying by itself; we just make it visible.
	ProfileStore.OnError:Connect(function(message, storeName, profileKey)
		warn("[DataService] ProfileStore operation failed")
	end)
	ProfileStore.OnOverwrite:Connect(function(storeName, profileKey)
		warn("[DataService] ProfileStore detected an external write")
	end)
	ProfileStore.OnCriticalToggle:Connect(function(isCritical)
		if isCritical then
			warn("[DataService] CRITICAL: many DataStore errors in a row, saves may be delayed")
		else
			log("DataStore errors cleared, saving is back to normal")
		end
	end)

	-- A client asks once for its full data after joining. We wait (with a limit) for the profile to load.
	local initialStateInFlight: { [Player]: boolean } = {}
	Remotes.GetInitialState.OnServerInvoke = function(player)
		if not Validate.rateLimit(player, "GetInitialState", 2) then
			return nil
		end
		if initialStateInFlight[player] then
			return nil
		end
		initialStateInFlight[player] = true
		local ok, result = pcall(function()
			local waited = 0
			while not DataService.IsLoaded(player) do
				if player.Parent ~= Players or waited >= INITIAL_STATE_TIMEOUT then
					return nil
				end
				task.wait(0.25)
				waited += 0.25
			end
			local snapshot = DataService.Get(player)
			if snapshot then
				for key, fn in snapshotExtras do -- derived values such as "rating"
					local ok, value = pcall(fn, player)
					if ok then
						snapshot[key] = value
					end
				end
			end
			return if snapshot then clientSnapshot(snapshot) else nil
		end)
		initialStateInFlight[player] = nil
		if not ok then
			warn("[DataService] Initial state request failed")
			return nil
		end
		return result
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayerAdded, player)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Players who joined before Start ran (can happen in Studio). onPlayerAdded ignores anyone already loading.
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	log(`Start, DataStoreState = {ProfileStore.DataStoreState}`)
end

return DataService
