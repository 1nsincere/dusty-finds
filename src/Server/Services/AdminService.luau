-- AdminService.luau
-- Purpose: owner/admin chat commands that work in the LIVE game (cash, levels, XP, items, relics, boxes, upgrades,
-- teleports, fly, speed, jump, heal, god, respawn, kick) on yourself or on other players. Only user IDs listed in Shared.Config.Admins can run them: the server
-- checks the speaker's UserId on every command, so other players typing them get nothing.
-- Owner: Dev 1 (Ace). Depends on: TextChatService (server-side TextChatCommands), DataService, EconomyService,
-- InventoryService, ShipmentService, PlotService, Shared.Config (Admins, Items, Crates, Upgrades, Economy), Remotes.Notify.
-- Targets: me | all | others | a name (start of username or display name, case-insensitive) | #userId (exactly one player).
-- Admin panel buttons (Sean 2026-12-06): RequestAdminAction runs the same COMMANDS (no second money / item system), starts or
-- ends a mini event (EventService) and sends dev announcements (AnnounceService). Same Admins check as the chat commands.
-- /npcoutfit (Ace 2026-12-09): customer outfits on every server (NpcOutfitService); the panel's NPCs tab uses it.
-- /title and /untitle (Sean 2026-12-08): give / take a saved title (`titlesGiven`; locked titles never), used by the panel's Give tab.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Admins = require(Config:WaitForChild("Admins"))
local Items = require(Config:WaitForChild("Items"))
local Crates = require(Config:WaitForChild("Crates"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Economy = require(Config:WaitForChild("Economy"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Log = require(script.Parent.Parent.Lib.Log)

local AdminService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("AdminService", DEBUG)
local S: { [string]: any } = {}

local function tell(admin: Player, text: string)
	Remotes.Notify:FireClient(admin, "Info", text)
end

-- "me" | "all" | "others" | name prefix -> list of players
local function targets(admin: Player, word: string?): { Player }
	word = string.lower(word or "me")
	if word == "me" then
		return { admin }
	end
	-- "#12345": exactly that player (the admin panel's player rows use it, so "Bob" never also hits "Bobby")
	local userId = tonumber(string.match(word, "^#(%d+)$"))
	if userId then
		local p = Players:GetPlayerByUserId(userId)
		return if p then { p } else {}
	end
	local list = {}
	for _, p in Players:GetPlayers() do
		if word == "all" or (word == "others" and p ~= admin)
			or string.sub(string.lower(p.Name), 1, #word) == word or string.sub(string.lower(p.DisplayName), 1, #word) == word then
			table.insert(list, p)
		end
	end
	return list
end

-- item id or display name (start of either, case-insensitive)
local function findItem(word: string?): string?
	if not word then
		return nil
	end
	local w = string.lower(word)
	for id, def in Items do
		if string.lower(id) == w then
			return id
		end
	end
	for id, def in Items do
		if string.sub(string.lower(id), 1, #w) == w or (def.name and string.find(string.lower(def.name), w, 1, true)) then
			return id
		end
	end
	return nil
end

local function giveRestored(p: Player, itemId: string, stars: number, golden: boolean): boolean
	local uid = S.InventoryService.Add(p, itemId, { state = "Restored", golden = golden })
	if not uid then
		return false
	end
	S.InventoryService.Update(p, uid, { stars = stars })
	return true
end

local function itemsOfRarity(rarity: string): { string }
	local list = {}
	for id, def in Items do
		if def.rarity == rarity then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

local function each(admin: Player, who: string?, fn: (Player) -> boolean?): number
	local list = targets(admin, who)
	if #list == 0 then
		tell(admin, "No player matches \"" .. tostring(who) .. "\"")
		return 0
	end
	local n = 0
	for _, p in list do
		if S.DataService.IsLoaded(p) and fn(p) ~= false then
			n += 1
		end
	end
	return n
end

local function whole(text: string?, min: number, max: number): number?
	local n = tonumber(text)
	if n == nil or n ~= n or n % 1 ~= 0 or n < min or n > max then
		return nil
	end
	return n
end

-- ===== the commands: name -> { usage, fn(admin, args) } =====
local COMMANDS: { [string]: { usage: string, run: (Player, { string }) -> () } } = {}

COMMANDS.cash = { usage = "/cash <who> <amount>  (negative takes money)", run = function(admin, a)
	local amount = whole(a[2], -1e9, 1e9)
	if not amount then return tell(admin, COMMANDS.cash.usage) end
	local n = each(admin, a[1], function(p)
		if amount >= 0 then
			return S.EconomyService.AddCash(p, amount, "Admin")
		end
		local cash = S.EconomyService.GetCash(p) or 0
		return S.DataService.Set(p, "cash", math.max(0, cash + amount))
	end)
	tell(admin, string.format("Cash %+d to %d player(s)", amount, n))
end }

COMMANDS.setcash = { usage = "/setcash <who> <amount>", run = function(admin, a)
	local amount = whole(a[2], 0, 1e12)
	if not amount then return tell(admin, COMMANDS.setcash.usage) end
	local n = each(admin, a[1], function(p) return S.DataService.Set(p, "cash", amount) end)
	tell(admin, string.format("Cash set to $%d for %d player(s)", amount, n))
end }

COMMANDS.level = { usage = "/level <who> <1-" .. Economy.MaxLevel .. ">", run = function(admin, a)
	local level = whole(a[2], 1, Economy.MaxLevel)
	if not level then return tell(admin, COMMANDS.level.usage) end
	local n = each(admin, a[1], function(p)
		S.DataService.Set(p, "xp", 0)
		return S.DataService.Set(p, "level", level)
	end)
	tell(admin, string.format("Level %d for %d player(s)", level, n))
end }

COMMANDS.xp = { usage = "/xp <who> <amount>  (level-ups + rewards happen)", run = function(admin, a)
	local amount = whole(a[2], 1, 1e9)
	if not amount then return tell(admin, COMMANDS.xp.usage) end
	local n = each(admin, a[1], function(p) return (S.EconomyService.AddXp(p, amount, true)) end)
	tell(admin, string.format("+%d XP for %d player(s)", amount, n))
end }

COMMANDS.give = { usage = "/give <who> <item> [stars 1-3] [golden]  (restored, ready to sell)", run = function(admin, a)
	local itemId = findItem(a[2])
	if not itemId then return tell(admin, "Unknown item \"" .. tostring(a[2]) .. "\". Try /items") end
	local stars = whole(a[3], 1, 3) or 3
	local golden = a[4] ~= nil and string.lower(a[4]) == "golden"
	local n = each(admin, a[1], function(p) return giveRestored(p, itemId, stars, golden) end)
	tell(admin, string.format("Gave %s%s %d★ to %d player(s)", if golden then "Golden " else "", Items[itemId].name or itemId, stars, n))
end }

COMMANDS.giveraw = { usage = "/giveraw <who> <item>  (dirty, needs restoring)", run = function(admin, a)
	local itemId = findItem(a[2])
	if not itemId then return tell(admin, "Unknown item. Try /items") end
	local n = each(admin, a[1], function(p) return S.InventoryService.Add(p, itemId, { state = "Dirty" }) ~= nil end)
	tell(admin, string.format("Gave dirty %s to %d player(s)", Items[itemId].name or itemId, n))
end }

COMMANDS.relic = { usage = "/relic <who> [item]  (golden 3★ Relic; random if no item)", run = function(admin, a)
	local relics = itemsOfRarity("Relic")
	local chosen = findItem(a[2])
	if chosen and Items[chosen].rarity ~= "Relic" then
		return tell(admin, "\"" .. tostring(a[2]) .. "\" is not a Relic. Relics: " .. table.concat(relics, ", "))
	end
	local n = each(admin, a[1], function(p)
		local id = chosen or relics[math.random(1, #relics)]
		return giveRestored(p, id, 3, true)
	end)
	tell(admin, string.format("Relic given to %d player(s)", n))
end }

-- Raw relic: the Lost Masterpiece in its DIRTY state (like /giveraw, but restricted to Relics), so you can play
-- the full restore -> sell flow on a relic without it arriving pre-restored and golden.
COMMANDS.relicraw = { usage = "/relicraw <who> [item]  (dirty Relic, needs restoring; random if no item)", run = function(admin, a)
	local relics = itemsOfRarity("Relic")
	local chosen = findItem(a[2])
	if chosen and Items[chosen].rarity ~= "Relic" then
		return tell(admin, "\"" .. tostring(a[2]) .. "\" is not a Relic. Relics: " .. table.concat(relics, ", "))
	end
	local n = each(admin, a[1], function(p)
		local id = chosen or relics[math.random(1, #relics)]
		return S.InventoryService.Add(p, id, { state = "Dirty" }) ~= nil
	end)
	tell(admin, string.format("Gave dirty %s to %d player(s)", if chosen then Items[chosen].name or chosen else "Relic", n))
end }

COMMANDS.rarity = { usage = "/rarity <who> <Common|Uncommon|Rare|Epic|Legendary|Relic|Mythic|Secret>  (one of each, 3★)", run = function(admin, a)
	local wanted = a[2] and (string.upper(string.sub(a[2], 1, 1)) .. string.lower(string.sub(a[2], 2))) or ""
	local list = itemsOfRarity(wanted)
	if #list == 0 then return tell(admin, COMMANDS.rarity.usage) end
	local n = each(admin, a[1], function(p)
		for _, id in list do giveRestored(p, id, 3, false) end
		return true
	end)
	tell(admin, string.format("%d %s item(s) each to %d player(s)", #list, wanted, n))
end }

COMMANDS.box = { usage = "/box <who> <crateId>", run = function(admin, a)
	local crateId
	for id in Crates do
		if a[2] and string.lower(id) == string.lower(a[2]) then crateId = id end
	end
	if not crateId then
		local ids = {}
		for id in Crates do table.insert(ids, id) end
		return tell(admin, "Crates: " .. table.concat(ids, ", "))
	end
	local n = each(admin, a[1], function(p)
		local boxId = HttpService:GenerateGUID(false)
		for _ = 1, Crates[crateId].itemCount do
			local itemId, golden = S.ShipmentService.RollItem(crateId)
			if itemId then
				S.InventoryService.Add(p, itemId, { state = "Unopened", golden = golden, crateId = crateId, boxId = boxId })
			end
		end
		return true
	end)
	tell(admin, string.format("%s box to %d player(s)", crateId, n))
end }

COMMANDS.sbox = { usage = "/sbox <who> [relic|mythic|secret]  (Sovereign box with a GUARANTEED special pull inside; rest roll normally)", run = function(admin, a)
	if not game:GetService("RunService"):IsStudio() then
		return tell(admin, "This command is only available in Studio.")
	end
	local crateId = "SovereignChest"
	local specials = { "Relic", "Mythic", "Secret" }
	local word = a[2] and (string.upper(string.sub(a[2], 1, 1)) .. string.lower(string.sub(a[2], 2))) or ""
	if #a > 2 or (word ~= "" and table.find(specials, word) == nil) then
		return tell(admin, COMMANDS.sbox.usage)
	end
	-- item ids of one rarity inside this crate's pool (specials are never Golden, like real special pulls)
	local function specialPool(rarity: string): { string }
		local ids = {}
		for _, id in Crates[crateId].pool or {} do
			if Items[id] and Items[id].rarity == rarity then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		return ids
	end
	local n = each(admin, a[1], function(p)
		local rarity = if word ~= "" then word else specials[math.random(1, #specials)]
		local pool = specialPool(rarity)
		if #pool == 0 then
			return false
		end
		return S.DataService.CommitReward(p, function()
			local boxId = HttpService:GenerateGUID(false)
			if not S.InventoryService.Add(p, pool[math.random(1, #pool)], { state = "Unopened", crateId = crateId, boxId = boxId }) then
				return false, "saveFailed"
			end
			for _ = 2, Crates[crateId].itemCount do
				local itemId, golden = S.ShipmentService.RollItem(crateId)
				if not itemId or not S.InventoryService.Add(p, itemId, { state = "Unopened", golden = golden, crateId = crateId, boxId = boxId }) then
					return false, "saveFailed"
				end
			end
			return true
		end)
	end)
	tell(admin, string.format("Sovereign box with a guaranteed special to %d player(s)", n))
end }

COMMANDS.maxupgrades = { usage = "/maxupgrades <who>", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		for id, def in Upgrades do
			S.DataService.Set(p, "upgrades." .. id, def.maxLevel)
		end
		S.PlotService.RefreshSlots(p)
		return true
	end)
	tell(admin, string.format("Max upgrades for %d player(s)", n))
end }

-- WP8 testing: /robber [who] [night|day]  (who = me | a name | all; sends a test robber to THEIR shop, stocks their shelves if empty)
-- Examples: /robber (you), /robber Sean, /robber Sean night, /robber all, /robber night, /robber day.
-- "night" also sets the clock to 20:00 for everyone (shops closed, the robber breaches the shutter); "day" puts the real clock back.
COMMANDS.mess = { usage = "/mess [who]  (drops a test mess in front of a stocked shelf)", run = function(admin, a)
	local why = nil
	local n = each(admin, a[1] or "me", function(p)
		local ok, reason = S.MessService.Spawn(p)
		why = reason or why
		return ok
	end)
	tell(admin, string.format("Mess added for %d player(s)%s", n, if why then ` ({why}: noShelf = put an item on a shelf, full = sweep first)` else ""))
end }

COMMANDS.robber = { usage = "/robber [who] [night|day]  (a test robber visits that player's shop; me / a name / all)", run = function(admin, a)
	local who, mode = a[1], string.lower(a[2] or "")
	if who and (string.lower(who) == "night" or string.lower(who) == "day") then
		who, mode = "me", string.lower(who) -- "/robber night" = for me, at night
	end
	if mode == "day" then
		workspace:SetAttribute("PHHourOverride", nil)
		return tell(admin, "Clock back to normal.")
	end
	if mode == "night" then
		workspace:SetAttribute("PHHourOverride", 20)
		tell(admin, "It's 8 PM now: shops are closed. Type /robber day to undo.")
	end
	local sent = 0
	local n = each(admin, who, function(p)
		local out = 0
		for _, item in S.DataService.GetValue(p, "inventory") or {} do
			if item.state == "Displayed" or item.state == "Exhibited" then
				out += 1
			end
		end
		if out < 2 then
			local ids = { "RubberDuck", "Teacup", "ToyCar", "AlarmClock" }
			for i, itemId in ids do
				local uid = S.InventoryService.Add(p, itemId, { state = "Restored" })
				if uid then
					S.InventoryService.Update(p, uid, { stars = 3 })
					if i <= 3 then S.DisplayService.PlaceDisplay(p, uid, i) else S.DisplayService.PlaceExhibit(p, uid, 1) end
				end
			end
			tell(p, "Put 4 items on your shelves for the robber to find.")
		end
		local visit, reason = S.RobberService.DebugSpawn(p)
		if visit == nil then
			tell(admin, p.Name .. ": no robber (" .. tostring(reason) .. ")")
			return false
		end
		sent += 1
		return true
	end)
	if n > 0 then
		tell(admin, string.format("Sent %d robber(s). They head for the shop at once: run to the shop, take out the Broom and bonk them 3 times!", sent))
	end
end }

COMMANDS["goto"] = { usage = "/goto <who>  (you go to them)", run = function(admin, a)
	local target = targets(admin, a[1])[1]
	local root = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if not root or not admin.Character then return tell(admin, "Can't find that player") end
	admin.Character:PivotTo(root.CFrame * CFrame.new(0, 0, 4))
end }

COMMANDS.bring = { usage = "/bring <who>  (they come to you)", run = function(admin, a)
	local root = admin.Character and admin.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local n = each(admin, a[1], function(p)
		if p ~= admin and p.Character then
			p.Character:PivotTo(root.CFrame * CFrame.new(math.random(-4, 4), 0, -4))
			return true
		end
		return false
	end)
	tell(admin, string.format("Brought %d player(s)", n))
end }

COMMANDS.fly = { usage = "/fly <who>  (toggle flight on/off)", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		local char = p.Character
		if not char then return false end
		char:SetAttribute("Flying", not char:GetAttribute("Flying"))
		return true
	end)
	tell(admin, string.format("Flight toggled for %d player(s)", n))
end }

COMMANDS.tp = { usage = "/tp <who> [toWho]  (tp to a player, or move them to someone)", run = function(admin, a)
	local fromList = targets(admin, a[1])
	local toList = targets(admin, a[2])
	local mover = if a[2] then fromList[1] else admin
	local dest = if a[2] then toList[1] else fromList[1]
	local destRoot = dest and dest.Character and dest.Character:FindFirstChild("HumanoidRootPart")
	if not destRoot or not mover.Character then return tell(admin, "Can't find that player") end
	mover.Character:PivotTo(destRoot.CFrame * CFrame.new(0, 0, 4))
end }

COMMANDS.speed = { usage = "/speed <who> <1-10>  (walk speed multiplier)", run = function(admin, a)
	local mult = whole(a[2], 1, 10)
	if not mult then return tell(admin, COMMANDS.speed.usage) end
	local n = each(admin, a[1], function(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not h then return false end
		h.WalkSpeed = 16 * mult
		return true
	end)
	tell(admin, string.format("Speed x%d for %d player(s)", mult, n))
end }

COMMANDS.jump = { usage = "/jump <who> <1-10>  (jump power multiplier)", run = function(admin, a)
	local mult = whole(a[2], 1, 10)
	if not mult then return tell(admin, COMMANDS.jump.usage) end
	local n = each(admin, a[1], function(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not h then return false end
		h.UseJumpPower = true
		h.JumpPower = 50 * mult
		return true
	end)
	tell(admin, string.format("Jump x%d for %d player(s)", mult, n))
end }

COMMANDS.heal = { usage = "/heal <who>", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if not h then return false end
		h.Health = h.MaxHealth
		return true
	end)
	tell(admin, string.format("Healed %d player(s)", n))
end }

COMMANDS.god = { usage = "/god <who>  (toggle invincibility)", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		local char = p.Character
		if not char then return false end
		local ff = char:FindFirstChildOfClass("ForceField")
		if ff then
			ff.Parent = nil
		else
			local field = Instance.new("ForceField")
			field.Duration = 1e6
			field.Parent = char
		end
		return true
	end)
	tell(admin, string.format("God mode toggled for %d player(s)", n))
end }

COMMANDS.respawn = { usage = "/respawn <who>", run = function(admin, a)
	local n = each(admin, a[1], function(p) p:LoadCharacter() return true end)
	tell(admin, string.format("Respawned %d player(s)", n))
end }

COMMANDS.kick = { usage = "/kick <who> [reason]", run = function(admin, a)
	local reason = a[2] and table.concat(a, " ", 2) or "Kicked by an admin"
	local n = each(admin, a[1], function(p)
		if p ~= admin then
			p:Kick(reason)
			return true
		end
		return false
	end)
	tell(admin, string.format("Kicked %d player(s)", n))
end }

COMMANDS.reset = { usage = "/reset <who>  (fresh start: progress wiped; settings and Robux purchases kept)", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		return S.DataService.ResetProgress(p)
	end)
	tell(admin, string.format("Reset progress for %d player(s)", n))
end }

local OWNER_ID = 2515374038 -- Ace (Shared.Config.Admins): the only one who can reset everyone in the live game
COMMANDS.resetall = { usage = "/resetall CONFIRM  (EVERY player, every server, offline ones on their next join. Owner only)", run = function(admin, a)
	if admin.UserId ~= OWNER_ID and not RunService:IsStudio() then
		tell(admin, "Only the game owner can reset everyone.")
		return
	end
	if a[1] ~= "CONFIRM" then
		tell(admin, "This wipes EVERY player's progress and can't be undone. Type /resetall CONFIRM to do it.")
		return
	end
	tell(admin, "Resetting everyone...")
	local ok, result = S.DataService.ResetEveryone()
	tell(admin, if ok then `Done: fresh start #{result}. Online players reset now, everyone else when they join.` else "Could not save the reset: " .. tostring(result))
end }

-- ===== Looks: skins, paints, themes, passes (2026-12-05: piece-by-piece control so every unlock state can be tested) =====

-- Which skins the words after <who> mean. Forms (case-insensitive; a trailing "use" is taken off first by the caller):
--   all | a rarity ("legendary") | a set ("sakura" = its shelf + pedestal + cashier; "machuca" = every colourway)
--   <shelf|pedestal|cashier> <set or colourway> ("pedestal sakura", "shelf machucateal") | an exact id ("CashierBakunawa")
local KIND_WORDS = { shelf = "Shelf", shelves = "Shelf", pedestal = "Pedestal", pedestals = "Pedestal", cashier = "Cashier", counter = "Cashier", till = "Cashier" }
local function findSkins(words: { string }): { string }
	local Skins = require(Config:WaitForChild("Skins"))
	local kind = KIND_WORDS[string.lower(words[1] or "")]
	local rest = string.lower(table.concat(words, "", if kind then 2 else 1))
	local ids = {}
	for _, skin in Skins.LIST do
		local id, set = string.lower(skin.id), string.lower(string.sub(skin.id, #skin.kind + 1)) -- "ShelfMachucaTeal" -> "machucateal"
		local ok
		if kind then
			ok = skin.kind == kind and (rest == "" or rest == "all" or set == rest or string.sub(set, 1, #rest) == rest)
		else
			ok = rest == "all" or id == rest or set == rest or string.lower(skin.rarity or "") == rest
				or (string.sub(set, 1, #rest) == rest and #rest >= 4) -- "machuca" = all three colourways
		end
		if ok then
			table.insert(ids, skin.id)
		end
	end
	-- an exact piece wins over prefix matches ("pedestal sakura" should not also pick a "PedestalSakuraX")
	if kind and rest ~= "" then
		for _, id in ids do
			if string.lower(id) == string.lower(kind) .. rest then
				return { id }
			end
		end
	end
	return ids
end

-- splits "<who> ... [use]" into who, the middle words, and whether "use" was at the end
local function splitUse(a: { string }): (string?, { string }, boolean)
	local words = table.move(a, 2, #a, 1, {})
	local use = false
	if #words > 0 and string.lower(words[#words]) == "use" then
		use = true
		table.remove(words)
	end
	return a[1], words, use
end

-- Takes a skin away (and puts the original look back on that spot if it was in use).
local function removeSkin(p: Player, skinId: string): boolean
	local Skins = require(Config:WaitForChild("Skins"))
	local skin = Skins.BY_ID[skinId]
	local data = S.DataService.Get(p)
	if skin == nil or data == nil or type(data.skins) ~= "table" then
		return false
	end
	if data.skins[Skins.FIELD[skin.kind]] == skinId then
		S.SkinService.Apply(p, skin.kind, "")
	end
	if data.skins.owned[skinId] then
		return S.DataService.Set(p, "skins.owned." .. skinId, nil)
	end
	return true
end

COMMANDS.skin = { usage = "/skin <who> [shelf|pedestal|cashier] <set|id|rarity|all> [use]  (e.g. /skin me pedestal sakura use, /skin me sakura, /skin me legendary)", run = function(admin, a)
	local who, words, use = splitUse(a)
	if #words == 0 then return tell(admin, COMMANDS.skin.usage) end
	local ids = findSkins(words)
	if #ids == 0 then return tell(admin, "Unknown skin \"" .. table.concat(words, " ") .. "\". Try /skins") end
	use = use and #ids <= 3 -- "use" with a whole rarity would just leave the last one on
	local n = each(admin, who, function(p)
		for _, id in ids do
			if not (S.SkinService.Grant(p, id, use)) then
				return false
			end
		end
		return true
	end)
	tell(admin, string.format("Gave %s%s to %d player(s)", if #ids > 6 then #ids .. " skins" else table.concat(ids, ", "), if use then " (in use)" else "", n))
end }

COMMANDS.unskin = { usage = "/unskin <who> [shelf|pedestal|cashier] <set|id|rarity|all>  (takes skins away, e.g. /unskin me cashier sakura)", run = function(admin, a)
	local who, words = splitUse(a)
	if #words == 0 then return tell(admin, COMMANDS.unskin.usage) end
	local ids = findSkins(words)
	if #ids == 0 then return tell(admin, "Unknown skin \"" .. table.concat(words, " ") .. "\". Try /skins") end
	local n = each(admin, who, function(p)
		for _, id in ids do
			removeSkin(p, id)
		end
		return true
	end)
	tell(admin, string.format("Took %s from %d player(s)", if #ids > 6 then #ids .. " skins" else table.concat(ids, ", "), n))
end }

-- Skin-set themes: own exactly 0-3 pieces of a set (shelf, then pedestal, then cashier) to test locked / Robux / free.
COMMANDS.setpieces = { usage = "/setpieces <who> <set> <0-3>  (own exactly that many pieces of a skin set, e.g. /setpieces me sakura 2)", run = function(admin, a)
	local Themes = require(Config:WaitForChild("Themes"))
	local count = whole(a[3], 0, 3)
	local word = string.lower(a[2] or "")
	local theme
	for _, t in Themes.LIST do
		if t.tier == "skinset" and string.lower(t.skinset) == word then
			theme = t
		end
	end
	if theme == nil or count == nil then return tell(admin, COMMANDS.setpieces.usage .. "  Sets: Gilded Celestial Machuca Runic Galleon Cosmic Sakura Perlas Bakunawa") end
	local pieces = Themes.setPieces(theme)
	local n = each(admin, a[1], function(p)
		for i, kind in Themes.SET_KINDS do
			for j, id in pieces[kind] do
				if i <= count and j == 1 then
					S.SkinService.Grant(p, id, false)
				else
					removeSkin(p, id)
				end
			end
		end
		return true
	end)
	tell(admin, string.format("%s: %d/3 pieces for %d player(s). Open the Paint Bar > Themes to see the card.", theme.skinset, count, n))
end }

-- paints: an exact id, the start of one ("wallsakura"), a kind ("wall"), "theme <name>" or "all"
local function findPaints(words: { string }): { string }
	local Paints = require(Config:WaitForChild("Paints"))
	local w = string.lower(table.concat(words, ""))
	local ids = {}
	for _, paint in Paints.LIST do
		local id = string.lower(paint.id)
		if w == "all" or id == w or string.lower(paint.kind) == w or (#w >= 4 and string.find(id, w, 1, true)) then
			table.insert(ids, paint.id)
		end
	end
	for _, id in ids do
		if string.lower(id) == w then
			return { id }
		end
	end
	return ids
end

local function removePaint(p: Player, paintId: string)
	local Paints = require(Config:WaitForChild("Paints"))
	local paint = Paints.BY_ID[paintId]
	local data = S.DataService.Get(p)
	if paint == nil or data == nil or type(data.paints) ~= "table" then
		return
	end
	if data.paints[Paints.FIELD[paint.kind]] == paintId then
		S.PaintService.Apply(p, paint.kind, "")
	end
	if data.paints.owned[paintId] then
		S.DataService.Set(p, "paints.owned." .. paintId, nil)
	end
end

COMMANDS.paint = { usage = "/paint <who> <paintId|part of one|wall|floor|trim|accent|all> [use]  (e.g. /paint me WallSetSakura use, /paint me sakura)", run = function(admin, a)
	local who, words, use = splitUse(a)
	if #words == 0 then return tell(admin, COMMANDS.paint.usage) end
	local ids = findPaints(words)
	if #ids == 0 then return tell(admin, "No paint matches \"" .. table.concat(words, " ") .. "\"") end
	use = use and #ids <= 4
	local n = each(admin, who, function(p)
		for _, id in ids do
			S.PaintService.Grant(p, id, use)
		end
		return true
	end)
	tell(admin, string.format("Gave %s%s to %d player(s)", if #ids > 6 then #ids .. " paints" else table.concat(ids, ", "), if use then " (in use)" else "", n))
end }

COMMANDS.unpaint = { usage = "/unpaint <who> <paintId|part of one|wall|floor|trim|accent|all>  (takes paints away; in use = back to the original look)", run = function(admin, a)
	local who, words = splitUse(a)
	if #words == 0 then return tell(admin, COMMANDS.unpaint.usage) end
	local ids = findPaints(words)
	if #ids == 0 then return tell(admin, "No paint matches \"" .. table.concat(words, " ") .. "\"") end
	local n = each(admin, who, function(p)
		for _, id in ids do
			removePaint(p, id)
		end
		return true
	end)
	tell(admin, string.format("Took %s from %d player(s)", if #ids > 6 then #ids .. " paints" else table.concat(ids, ", "), n))
end }

-- Dev 1: give / take a Robux pass for free while testing (Config.Monetization ids: ThemeArcade, ThemeCabin, GlowPack, SavedLayouts,
-- Companion, BigStorage, VIP). Gives what the pass includes (theme items); /unpass only removes the pass flag.
local function passIdOf(word: string?): string?
	local Monetization = require(Config:WaitForChild("Monetization"))
	for _, pass in Monetization.PASSES do
		if string.lower(pass.id) == string.lower(word or "") then
			return pass.id
		end
	end
	return nil
end
-- "all" = every pass id; otherwise one id (or nil)
local function passIdsOf(word: string?): { string }?
	local Monetization = require(Config:WaitForChild("Monetization"))
	if string.lower(word or "") == "all" then
		local all = {}
		for _, pass in Monetization.PASSES do
			table.insert(all, pass.id)
		end
		return all
	end
	local id = passIdOf(word)
	return if id then { id } else nil
end
COMMANDS.pass = { usage = "/pass <who> <passId|all>  (e.g. /pass me vip, /pass me ThemeSetSakura, /pass me all)", run = function(admin, a)
	local ids = passIdsOf(a[2])
	if ids == nil then return tell(admin, COMMANDS.pass.usage) end
	local n = each(admin, a[1], function(p)
		for _, id in ids do
			S.MonetizationService.Grant(p, id, #ids > 1)
		end
		return true
	end)
	tell(admin, string.format("Gave %s to %d player(s)", if #ids > 1 then #ids .. " passes" else "the " .. ids[1] .. " pass", n))
end }
COMMANDS.unpass = { usage = "/unpass <who> <passId|all>  (takes the pass flag back; theme items stay owned)", run = function(admin, a)
	local ids = passIdsOf(a[2])
	if ids == nil then return tell(admin, COMMANDS.unpass.usage) end
	local n = each(admin, a[1], function(p)
		for _, id in ids do
			S.DataService.Set(p, "entitlements." .. id, nil)
		end
		S.MonetizationService.PublishCosmetics(p)
		return true
	end)
	tell(admin, string.format("Took %s from %d player(s)", if #ids > 1 then #ids .. " passes" else "the " .. ids[1] .. " pass", n))
end }

-- Sean 2026-12-08: give / take a TITLE. Saved in `titlesGiven` (stays after rejoining) and counts as owned (Shared/Titles.Owns),
-- so they can wear it from the Titles menu. Locked titles (Founder, The Architect, Lead Developer) can never be given.
-- Name = a title id or its text, spaces and case ignored ("contentcreator", "Content Creator", "vip").
local function titleOf(words: { string }): { [string]: any }?
	local TitleHelpers = require(Shared:WaitForChild("Titles"))
	local key = string.lower((string.gsub(table.concat(words, ""), "%s", "")))
	if key == "" then
		return nil
	end
	for _, group in { require(Config:WaitForChild("Titles")).Special, require(Config:WaitForChild("Titles")).Level, TitleHelpers.Achievement } do
		for _, def in group do
			if string.lower(def.id) == key or string.lower((string.gsub(def.text, "%s", ""))) == key then
				return def
			end
		end
	end
	return nil
end
COMMANDS.title = { usage = "/title <who> <titleId|name>  (gives a title they keep, e.g. /title me ContentCreator, /title Bob vip)", run = function(admin, a)
	local def = titleOf({ table.unpack(a, 2) })
	if def == nil then return tell(admin, COMMANDS.title.usage) end
	if def.locked then return tell(admin, `🔒 {def.text} belongs to one account only and can't be given.`) end
	local n = each(admin, a[1], function(p)
		if not S.DataService.Set(p, "titlesGiven." .. def.id, true) then
			return false
		end
		S.ProgressionService.Refresh(p)
		Remotes.Notify:FireClient(p, "Good", `🏷️ You got the title {def.text}! Wear it from the Titles menu.`)
		return true
	end)
	tell(admin, `Gave the {def.text} title to {n} player(s)`)
end }
COMMANDS.untitle = { usage = "/untitle <who> <titleId|name>  (takes a given title back; they go back to Auto if they wore it)", run = function(admin, a)
	local def = titleOf({ table.unpack(a, 2) })
	if def == nil then return tell(admin, COMMANDS.untitle.usage) end
	local n = each(admin, a[1], function(p)
		if S.DataService.GetValue(p, "titlesGiven." .. def.id) ~= true then
			return false -- never given (level / achievement titles they earned stay theirs)
		end
		S.DataService.Set(p, "titlesGiven." .. def.id, nil)
		S.ProgressionService.Refresh(p)
		return true
	end)
	tell(admin, `Took the {def.text} title from {n} player(s)`)
end }

-- Sean 2026-11-29: give AND put on a whole shop theme in one go: its 4 paints (walls, floor, trim, accent) and, for a pass theme,
-- the pass with its matching shelf / pedestal / counter skins. Name = a Config/Themes id or part of it ("arcade", "RetroArcade").
COMMANDS.theme = { usage = "/theme <who> <theme>  (gives + uses a whole shop look, e.g. /theme me arcade; ids in Config/Themes)", run = function(admin, a)
	local Themes = require(Config:WaitForChild("Themes"))
	local Monetization = require(Config:WaitForChild("Monetization"))
	local word = string.lower(a[2] or "")
	local theme = nil
	for _, t in Themes.LIST or Themes do
		if type(t) == "table" and type(t.id) == "string" and word ~= "" then
			local id, name = string.lower(t.id), string.lower(t.name or "")
			if id == word or string.find(id, word, 1, true) or string.find(name, word, 1, true) then
				theme = t
				break
			end
		end
	end
	if theme == nil then return tell(admin, COMMANDS.theme.usage) end
	local pass = theme.pass and Monetization.BY_PASS[theme.pass]
	local n = each(admin, a[1], function(p)
		if pass then
			if not S.MonetizationService.Grant(p, pass.id, true) then -- the pass: its paints + skins become owned
				return false
			end
		end
		for _, slot in Themes.SLOTS do
			local paintId = theme.looks and theme.looks[slot]
			if type(paintId) == "string" and paintId ~= "" and not S.PaintService.Grant(p, paintId, false) then
				return false
			end
		end
		if not S.PaintService.ApplyTheme(p, theme.id) then
			return false
		end
		for _, skinId in (pass and pass.grants and pass.grants.skins) or {} do
			S.SkinService.Grant(p, skinId, true) -- and use it
		end
		return true
	end)
	tell(admin, string.format("Put the %s theme on %d player(s)' shop", theme.name or theme.id, n))
end }

-- Takes a whole theme back: its 4 paints and its pass (the look goes back to the original), so a claim / purchase can be tried again.
COMMANDS.untheme = { usage = "/untheme <who> <theme>  (takes a theme's paints and pass away, e.g. /untheme me sakura)", run = function(admin, a)
	local Themes = require(Config:WaitForChild("Themes"))
	local word = string.lower(a[2] or "")
	local theme
	for _, t in Themes.LIST do
		local id, name = string.lower(t.id), string.lower(t.name or "")
		if word ~= "" and (id == word or string.find(id, word, 1, true) or string.find(name, word, 1, true)) then
			theme = t
			break
		end
	end
	if theme == nil then return tell(admin, COMMANDS.untheme.usage) end
	local n = each(admin, a[1], function(p)
		for _, id in Themes.paintIds(theme) do
			removePaint(p, id)
		end
		if theme.pass then
			S.DataService.Set(p, "entitlements." .. theme.pass, nil)
			S.MonetizationService.PublishCosmetics(p)
		end
		return true
	end)
	tell(admin, string.format("Took the %s theme from %d player(s)", theme.name or theme.id, n))
end }

-- "God mode" for testing: everything a player can own. Max level, $10M, every upgrade, skin, paint and pass.
COMMANDS.unlockall = { usage = "/unlockall <who>  (max level, $10M, all upgrades, every skin, paint and pass)", run = function(admin, a)
	local who = a[1] or "me"
	COMMANDS.level.run(admin, { who, tostring(Economy.MaxLevel) })
	COMMANDS.setcash.run(admin, { who, "10000000" })
	COMMANDS.maxupgrades.run(admin, { who })
	COMMANDS.skin.run(admin, { who, "all" })
	COMMANDS.paint.run(admin, { who, "all" })
	COMMANDS.pass.run(admin, { who, "all" })
	tell(admin, "Everything unlocked. /lockall takes the looks back; /reset wipes progress.")
end }

-- The opposite for looks only: no skins, paints or passes, original shop look (level, cash, items and upgrades stay).
COMMANDS.lockall = { usage = "/lockall <who>  (removes every skin, paint and pass; keeps level, cash, items, upgrades)", run = function(admin, a)
	local who = a[1] or "me"
	COMMANDS.unskin.run(admin, { who, "all" })
	COMMANDS.unpaint.run(admin, { who, "all" })
	COMMANDS.unpass.run(admin, { who, "all" })
end }

COMMANDS.skins ={ usage = "/skins  (list skin ids)", run = function(admin)
	local Skins = require(Config:WaitForChild("Skins"))
	local byRarity = {}
	for _, skin in Skins.LIST do
		byRarity[skin.rarity] = byRarity[skin.rarity] or {}
		table.insert(byRarity[skin.rarity], skin.id)
	end
	for _, r in { "Mythic", "Relic", "Legendary", "Epic", "Rare", "Uncommon", "Common" } do
		if byRarity[r] then
			tell(admin, r .. ": " .. table.concat(byRarity[r], ", "))
		end
	end
end }

COMMANDS.items = { usage = "/items", run = function(admin)
	local byRarity = {}
	for _, r in { "Secret", "Mythic", "Relic", "Legendary", "Epic", "Rare", "Uncommon", "Common" } do
		table.insert(byRarity, r .. ": " .. table.concat(itemsOfRarity(r), ", "))
	end
	for _, line in byRarity do
		tell(admin, line)
	end
end }

-- ===== 2026-12-02 testing helpers: raw items by rarity, progress presets, clear, stars =====
local function capRarity(word: string?): string
	return word and (string.upper(string.sub(word, 1, 1)) .. string.lower(string.sub(word, 2))) or ""
end

COMMANDS.rawrarity = { usage = "/rawrarity <who> <rarity> [count 1-20]  (random DIRTY items of that rarity, to restore)", run = function(admin, a)
	local wanted = capRarity(a[2])
	local list = itemsOfRarity(wanted)
	if #list == 0 then return tell(admin, "Rarities: Common Uncommon Rare Epic Legendary Mythic Relic Secret") end
	local count = whole(a[3], 1, 20) or 1
	local n = each(admin, a[1], function(p)
		for _ = 1, count do
			S.InventoryService.Add(p, list[math.random(1, #list)], { state = "Dirty" })
		end
		return true
	end)
	tell(admin, string.format("%d dirty %s item(s) to %d player(s)", count, wanted, n))
end }

COMMANDS.giverarity = { usage = "/giverarity <who> <rarity> [count 1-20]  (random RESTORED 3★ items of that rarity)", run = function(admin, a)
	local wanted = capRarity(a[2])
	local list = itemsOfRarity(wanted)
	if #list == 0 then return tell(admin, "Rarities: Common Uncommon Rare Epic Legendary Mythic Relic Secret") end
	local count = whole(a[3], 1, 20) or 1
	local n = each(admin, a[1], function(p)
		for _ = 1, count do giveRestored(p, list[math.random(1, #list)], 3, false) end
		return true
	end)
	tell(admin, string.format("%d restored %s item(s) to %d player(s)", count, wanted, n))
end }

COMMANDS.stars = { usage = "/stars <who> <1-3>  (set the stars of every restored item they own)", run = function(admin, a)
	local stars = whole(a[2], 1, 3)
	if not stars then return tell(admin, COMMANDS.stars.usage) end
	local n = each(admin, a[1], function(p)
		local inv = S.DataService.Get(p, "inventory") or {}
		for uid, item in inv do
			if item.state == "Restored" then S.InventoryService.Update(p, uid, { stars = stars }) end
		end
		return true
	end)
	tell(admin, string.format("Restored items set to %d★ for %d player(s)", stars, n))
end }

COMMANDS.clearitems = { usage = "/clearitems <who>  (empties their inventory, keeps cash / level / upgrades)", run = function(admin, a)
	local n = each(admin, a[1], function(p)
		local ok = S.DataService.Set(p, "inventory", {})
		S.PlotService.RefreshSlots(p)
		return ok
	end)
	tell(admin, string.format("Inventory cleared for %d player(s)", n))
end }

-- Jump straight to a stage of the game: level + cash (+ upgrades at the end).
local PRESETS = {
	start = { level = 1, cash = 100 }, early = { level = 5, cash = 2000 }, mid = { level = 15, cash = 25000 },
	late = { level = 30, cash = 250000 }, ["end"] = { level = Economy.MaxLevel, cash = 5000000, maxUpgrades = true },
}
COMMANDS.preset = { usage = "/preset <who> <start|early|mid|late|end>  (jump to a stage: level + cash, end = max upgrades too)", run = function(admin, a)
	local p = PRESETS[string.lower(a[2] or "")]
	if not p then return tell(admin, COMMANDS.preset.usage) end
	COMMANDS.level.run(admin, { a[1], tostring(p.level) })
	COMMANDS.setcash.run(admin, { a[1], tostring(p.cash) })
	if p.maxUpgrades then COMMANDS.maxupgrades.run(admin, { a[1] }) end
end }

-- /time: sets the shop clock for everyone (the same PHHourOverride /robber uses). Day = shops open, night = shops closed.
local TIME_WORDS = { dawn = 6, morning = 9, day = 12, noon = 12, afternoon = 15, dusk = 17.5, sunset = 17.5, night = 21, midnight = 0 }
COMMANDS.time = { usage = "/time <day|night|dawn|dusk|noon|midnight|0-24|auto>  (set the clock for everyone; auto = back to normal)", run = function(admin, a)
	local word = string.lower(a[1] or "")
	if word == "auto" or word == "normal" or word == "reset" then
		workspace:SetAttribute("PHHourOverride", nil)
		return tell(admin, "Clock back to normal.")
	end
	local hour = TIME_WORDS[word] or tonumber(word)
	if hour == nil or hour ~= hour or hour < 0 or hour > 24 then
		return tell(admin, COMMANDS.time.usage)
	end
	workspace:SetAttribute("PHHourOverride", hour % 24)
	tell(admin, string.format("Clock set to %02d:%02d (%s). /time auto puts it back.", math.floor(hour % 24), math.floor((hour % 1) * 60), if hour >= 7 and hour < 19 then "shops open" else "shops closed"))
end }

COMMANDS.crates = { usage = "/crates  (list every crate id with its price and unlock level)", run = function(admin)
	local rows = {}
	for id, def in Crates do table.insert(rows, { id = id, price = def.price or 0, level = def.requiredLevel or 1 }) end
	table.sort(rows, function(x, y) return x.price < y.price end)
	for _, r in rows do tell(admin, string.format("%s  $%d  (Lv %d)", r.id, r.price, r.level)) end
end }

-- Docs/17 temporary staff, for testing: /staff gives one free, /unstaff takes them away, /shift counts a shift as done.
COMMANDS.staff = { usage = "/staff <who> <Restorer|Merchandiser> <Common|Rare|Epic|Legendary>  (gives free staff for 3 shifts, e.g. /staff me restorer epic)", run = function(admin, a)
	local word = string.lower(a[2] or "")
	local role = if word == "restorer" then "Restorer" elseif word == "merchandiser" then "Merchandiser" else nil
	local rarityWord = string.lower(a[3] or "")
	local rarity = nil
	for _, r in require(Config:WaitForChild("Staff")).Rarities do
		if string.lower(r) == rarityWord then rarity = r end
	end
	if role == nil or rarity == nil or S.StaffService == nil then return tell(admin, COMMANDS.staff.usage) end
	local n = each(admin, a[1], function(p)
		return (S.StaffService.Grant(p, role, rarity))
	end)
	tell(admin, `Gave a {rarity} {role} to {n} player(s)`)
end }
COMMANDS.staffstock = { usage = "/staffstock  (new staff at a random jeepney stop right now, this server only)", run = function(admin)
	if S.StaffService == nil then return tell(admin, "Staff are not available.") end
	tell(admin, `New staff at the {S.StaffService.NewStock()} jeepney stop`)
end }
COMMANDS.unstaff = { usage = "/unstaff <who>  (takes both working staff away, no refund)", run = function(admin, a)
	if S.StaffService == nil then return tell(admin, "Staff are not available.") end
	local n = each(admin, a[1], function(p)
		local a1 = S.StaffService.Fire(p, "Restorer")
		local a2 = S.StaffService.Fire(p, "Merchandiser")
		return a1 or a2
	end)
	tell(admin, `Let staff go for {n} player(s)`)
end }
COMMANDS.shift = { usage = "/shift <who>  (counts the current shift of both hired staff as finished)", run = function(admin, a)
	if S.StaffService == nil then return tell(admin, "Staff are not available.") end
	local n = each(admin, a[1], function(p)
		local a1 = S.StaffService.SkipShift(p, "Restorer")
		local a2 = S.StaffService.SkipShift(p, "Merchandiser")
		return a1 or a2
	end)
	tell(admin, `Finished a shift for {n} player(s)`)
end }

COMMANDS.npcoutfit = { usage = "/npcoutfit <add|replace|remove|list> <Kid|Teen|Grandpa|Collector|Town+look> [number] [username]  (customer and townsfolk outfits on every server; townsfolk: /npcoutfit add TownVendor, remove TownVendor 1)", run = function(admin, a)
	if S.NpcOutfitService == nil then
		return tell(admin, "Customer outfits are not available.")
	end
	local message = S.NpcOutfitService.Command(admin, a)
	if message then
		tell(admin, message)
	end
end }

-- which tab of the panel a command lives in
local CATEGORY: { [string]: string } = {}
for cat, names in {
	Progress = { "preset", "unlockall", "cash", "setcash", "level", "xp", "maxupgrades", "reset", "resetall" },
	Looks = { "skin", "unskin", "setpieces", "paint", "unpaint", "theme", "untheme", "pass", "unpass", "title", "untitle", "lockall", "skins" },
	Items = { "giveraw", "give", "rawrarity", "giverarity", "rarity", "relic", "relicraw", "box", "sbox", "stars", "clearitems", "items", "crates" },
	Player = { "goto", "bring", "tp", "fly", "speed", "jump", "heal", "god", "respawn", "kick" },
	Events = { "robber", "mess", "time", "staff", "unstaff", "shift", "staffstock" },
	NPCs = { "npcoutfit" },
} do
	for _, n in names do CATEGORY[n] = cat end
end

COMMANDS.admin = { usage = "/admin  (open this command panel)", run = function(admin)
	-- The card itself is built on the admin's client (AdminPanelController); only admins ever receive this.
	local list = {}
	for name, cmd in COMMANDS do
		table.insert(list, { name = name, usage = cmd.usage, cat = CATEGORY[name] or "Other" })
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	Remotes.AdminPanel:FireClient(admin, list)
end }

local function run(admin: Player, name: string, text: string)
	if Admins[admin.UserId] == nil then
		return -- not an admin: silently ignored
	end
	local cmd = COMMANDS[name]
	if not cmd then
		return
	end
	local args = {}
	for word in string.gmatch(text, "%S+") do
		table.insert(args, word)
	end
	table.remove(args, 1) -- the "/name" itself
	local ok, err = pcall(cmd.run, admin, args)
	if not ok then
		tell(admin, "Error: " .. tostring(err))
	end
	log.info(admin.Name, "ran", text)
end

-- ===== Admin panel buttons (RequestAdminAction) =====
-- (action, ...): "cmd" (name, { args }) runs a COMMANDS entry, "startEvent" (eventId, warningSeconds), "endEvent",
-- "announce" (text, style, scope), "open" (the panel, like /admin). Admins only, 5 actions a second.
local ACTION_RATE = 5
local actionWindow: { [number]: { at: number, count: number } } = {}

local function rateOk(admin: Player): boolean
	local now = os.clock()
	local w = actionWindow[admin.UserId]
	if w == nil or now - w.at >= 1 then
		actionWindow[admin.UserId] = { at = now, count = 1 }
		return true
	end
	w.count += 1
	return w.count <= ACTION_RATE
end

local function validArgs(args: any): boolean
	if type(args) ~= "table" or #args > 12 then
		return false
	end
	local n = 0
	for key, value in args do
		n += 1
		if type(key) ~= "number" or type(value) ~= "string" or #value > 80 then
			return false
		end
	end
	return n == #args
end

local function onAdminAction(admin: Player, action: any, a1: any, a2: any, a3: any)
	if Admins[admin.UserId] == nil then
		return -- not an admin: silently ignored, exactly like the chat commands
	end
	if type(action) ~= "string" or not rateOk(admin) then
		return
	end
	if action == "cmd" then
		local cmd = type(a1) == "string" and COMMANDS[a1] or nil
		if cmd == nil then
			return tell(admin, "Unknown command.")
		elseif not validArgs(a2) then
			return tell(admin, "Bad input: up to 12 words, 80 characters each.")
		end
		local ok, err = pcall(cmd.run, admin, table.clone(a2))
		if not ok then
			tell(admin, "Error: " .. tostring(err))
		end
		log.info(admin.Name, "panel ran", a1, table.concat(a2, " "))
	elseif action == "startEvent" then
		local seconds = tonumber(a2)
		if type(a1) ~= "string" or S.EventService == nil then
			return
		end
		local warning = if seconds and seconds == seconds then math.clamp(math.floor(seconds), 5, 600) else nil
		if S.AdminEventService and S.AdminEventService.IsAdminEvent(a1) then -- a3 = "server" | "all"
			local started, message = S.AdminEventService.Launch(admin, a1, warning, a3)
			tell(admin, message)
			log.info(admin.Name, "panel admin event", a1, a3, started)
			return
		end
		local ok, reason = S.EventService.StartNow(a1, warning)
		tell(admin, if ok then `🎉 {a1} starting (warning first).` else `Can't start: {reason}`)
		log.info(admin.Name, "panel started event", a1, ok)
	elseif action == "endEvent" then
		if S.EventService == nil or S.EventService.EndNow == nil then
			return
		end
		local ok, reason = S.EventService.EndNow()
		tell(admin, if ok then "🛑 Event ended." else `Can't end: {reason}`)
		log.info(admin.Name, "panel ended the event", ok)
	elseif action == "announce" then
		if S.AnnounceService == nil then
			return tell(admin, "Announcements are not available.")
		end
		local _, message = S.AnnounceService.Send(admin, a1, a2, a3)
		tell(admin, message)
	elseif action == "open" then
		COMMANDS.admin.run(admin, {})
	end
end

function AdminService.Init(services)
	S = services
	log.info("Init")
end

-- Welcome toast for admins: sent once their client HUD is up (delay), so it isn't lost during loading.
local function welcomeAdmin(player: Player)
	if Admins[player.UserId] == nil then
		return
	end
	task.delay(8, function()
		if player.Parent then
			Remotes.Notify:FireClient(player, "Info", "⚡ You have the power! Type /admin in chat to see your commands.")
		end
	end)
end

function AdminService.Start()
	S.DataService.OnReset(function(p)
		S.PlotService.RefreshSlots(p)
		Remotes.Notify:FireClient(p, "Info", "✨ Your progress was reset. Fresh start!")
	end)
	-- Admins get a welcome notification when they join.
	Players.PlayerAdded:Connect(welcomeAdmin)
	for _, player in Players:GetPlayers() do
		welcomeAdmin(player)
	end
	-- Server-created TextChatCommands: Triggered fires here on the server with the speaker; the text is not posted to chat.
	local folder = TextChatService:FindFirstChild("AdminCommands") or Instance.new("Folder")
	folder.Name = "AdminCommands"
	folder.Parent = TextChatService
	for name in COMMANDS do
		local alias = "/" .. name
		local existing = folder:FindFirstChild(name)
		local command = existing or Instance.new("TextChatCommand")
		command.Name = name
		command.PrimaryAlias = alias
		command.Parent = folder
		command.Triggered:Connect(function(source: TextSource, text: string)
			local admin = Players:GetPlayerByUserId(source.UserId)
			if admin then
				run(admin, name, text)
			end
		end)
	end
	Remotes.RequestAdminAction.OnServerEvent:Connect(function(player, action, a1, a2, a3)
		local ok, err = pcall(onAdminAction, player, action, a1, a2, a3)
		if not ok then
			warn("[AdminService] panel action failed:", tostring(err))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		actionWindow[player.UserId] = nil
	end)
	log.info("Start: admin commands for", #(function() local t = {} for id in Admins do table.insert(t, id) end return t end)(), "admin(s)")
end

return AdminService
