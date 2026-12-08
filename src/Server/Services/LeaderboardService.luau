-- LeaderboardService.luau
-- Purpose: keeps the physical leaderboards updated. LeaderboardType "Cash" (most cash) and "BestItem" (most valuable
-- SHOP = the total value of every item the player owns, RAP-style), and since 2026-12-06 the two museum boards:
-- "Collectors" (different items found in the Collection Book, counted like the book: items with a crate tier) and
-- "Restorers" (all-time items restored, stats.restored). Values are ALL-TIME records kept in a DataStore, so a player
-- stays on the board after leaving (Rolimon-style); online players' live values merge into their records. The top 3
-- of each board also get a physical avatar of themselves dancing on the podiums beside the board.
-- Boards are found by the LeaderboardType attribute, so they can be moved or re-decorated freely. A board type with
-- no model in the place is simply skipped. Since 2026-12-06 all four stand in a row on the museum terrace
-- (Workspace.MuseumBoards; the old Park Cash / BestItem boards had gone missing from the place and were rebuilt there).
-- Leaderboard titles (Sean 2026-12-09): the top Config/Titles.LeaderTop of each board get its title (player attribute, see
-- updateTitles), with a toast when they get in.
-- Owner: Dev 1 (Ace); museum boards added by Sean (Ace to OK). Depends on: DataService (cash, inventory, collection,
-- stats), Shared.Formulas (item value), Config.Items (names, tiers).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Formulas = require(ReplicatedStorage.Shared:WaitForChild("Formulas"))
local Items = require(ReplicatedStorage.Shared.Config:WaitForChild("Items"))
local TitleConfig = require(ReplicatedStorage.Shared.Config:WaitForChild("Titles"))
local Remotes = require(ReplicatedStorage.Shared:WaitForChild("Remotes"))

local DataService = nil -- set in Init from the services table

local UPDATE_INTERVAL = 20 -- seconds between refreshes
local ROW_COUNT = 5
local PODIUM_COUNT = 3
local RECORDS_KEY = "Records" -- one key holding every player's all-time bests
local STORE_NAME = if RunService:IsStudio() then "LeaderboardRecords_DEV" else "LeaderboardRecords_v1"

-- Roblox's own default R15 dance emotes, same ones the Townsfolk NPCs already use in this game.
local DANCE_ANIM_IDS = { 507771019, 507776043, 507777268 }

local LeaderboardService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local boards = {} -- [LeaderboardType] = Model (re-found every refresh, so a moved board is picked up)

-- Every board type: which record field it ranks and what the small line under the name shows.
local BOARD_TYPES = {
	Cash = { metric = "cash", sub = "none" },
	BestItem = { metric = "totalValue", sub = "bestItem" },
	Collectors = { metric = "found", sub = "bookPercent" },
	Restorers = { metric = "restored", sub = "none" },
}
local BOARD_ORDER = { "Cash", "BestItem", "Collectors", "Restorers" } -- fixed refresh order
local lastFoundText = "" -- which boards the last refresh found, logged only when it changes
local avatarCache = {} -- [userId] = thumbnail content string
local descCache = {} -- [userId] = HumanoidDescription (avatar look for podium NPCs)
local store = nil -- DataStore, created lazily so a DataStore outage never blocks startup
local records = {} -- [tostring(userId)] = { name, cash, totalValue, itemName, found, restored } all-time bests
local recordsDirty = false -- true when a live player beat a stored record and we should save
local podiumState = {} -- [boardType] = { userIds = {n,n,n}, token = n } current podium occupants + rebuild token

local function log(...)
	if DEBUG then
		print("[LeaderboardService]", ...)
	end
end

-- 1234567 -> "1,234,567"
local function comma(n: number): string
	n = math.floor(math.max(0, n))
	local formatted = tostring(n)
	while true do
		local k, replaced = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = k
		if replaced == 0 then
			break
		end
	end
	return formatted
end

-- A number field of an old record, 0 when missing (records saved before 2026-12-06 have no found / restored).
local function num(v: any): number
	return if type(v) == "number" then v else 0
end

-- The Collection Book's size: every item with a crate tier (same rule as CollectionController.buildPages).
local function bookTotal(): number
	local n = 0
	for _, def in Items do
		if type(def) == "table" and type(def.tier) == "number" then
			n += 1
		end
	end
	return n
end
local BOOK_TOTAL = bookTotal()
LeaderboardService.BOOK_TOTAL = BOOK_TOTAL

-- How many different book items a collection has found ({ [itemId] = { found = true, ... } }). Pure, for tests.
function LeaderboardService.CountFound(collection: any): number
	if type(collection) ~= "table" then
		return 0
	end
	local n = 0
	for itemId, entry in collection do
		local def = Items[itemId]
		if type(entry) == "table" and entry.found and type(def) == "table" and type(def.tier) == "number" then
			n += 1
		end
	end
	return n
end

-- The big number on the right of a row. Pure, for tests.
function LeaderboardService.FormatValue(metric: string, n: number): string
	if metric == "found" then
		return `{comma(n)} / {BOOK_TOTAL}`
	elseif metric == "restored" then
		return comma(n) .. " restored"
	end
	return "$" .. comma(n)
end

-- A stored record read safely: every field typed, missing ones 0 / "". Pure, for tests.
function LeaderboardService.ReadRecord(r: any): { [string]: any }?
	if type(r) ~= "table" then
		return nil
	end
	return {
		name = if type(r.name) == "string" then r.name else "?",
		cash = num(r.cash),
		totalValue = num(r.totalValue),
		itemName = if type(r.itemName) == "string" then r.itemName else "",
		found = num(r.found),
		restored = num(r.restored),
	}
end

-- The DataStore, or nil if it can't be opened (boards still work, records just aren't saved this session).
local function ensureStore()
	if store == nil then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		if ok then
			store = result
		else
			warn("[LeaderboardService] could not open DataStore:", result)
		end
	end
	return store
end

-- Load every player's all-time records once. A failed load just means empty records (they rebuild as people play).
local function loadRecords()
	local s = ensureStore()
	if s == nil then
		return
	end
	local ok, data = pcall(function()
		return s:GetAsync(RECORDS_KEY)
	end)
	if ok and type(data) == "table" then
		for key, r in data do
			local read = LeaderboardService.ReadRecord(r)
			if read then
				records[key] = read
			end
		end
	elseif not ok then
		warn("[LeaderboardService] record load failed (boards start empty of history):", data)
	end
	local count = 0
	for _ in records do
		count += 1
	end
	log("loaded all-time records for", count, "player(s)")
end

-- Save records, merging field-by-field with whatever is stored so two servers never overwrite each other's highs.
local function saveRecords()
	local s = ensureStore()
	if s == nil then
		return
	end
	local snapshot = {}
	for key, r in records do
		snapshot[key] = {
			name = r.name,
			cash = r.cash,
			totalValue = r.totalValue,
			itemName = r.itemName,
			found = r.found,
			restored = r.restored,
		}
	end
	local ok, err = pcall(function()
		s:UpdateAsync(RECORDS_KEY, function(old)
			old = if type(old) == "table" then old else {}
			for key, r in snapshot do
				local o = if type(old[key]) == "table" then old[key] else { name = r.name, cash = 0, totalValue = 0, itemName = "" }
				local oldTotal = num(o.totalValue)
				local merged = {
					name = r.name, -- newest display name wins
					cash = math.max(r.cash, num(o.cash)),
					totalValue = math.max(r.totalValue, oldTotal),
					itemName = if r.totalValue > oldTotal then r.itemName elseif type(o.itemName) == "string" then o.itemName else "",
					found = math.max(r.found, num(o.found)),
					restored = math.max(r.restored, num(o.restored)),
				}
				old[key] = merged
			end
			return old
		end)
	end)
	if not ok then
		warn("[LeaderboardService] record save failed (will retry on next change):", err)
		recordsDirty = true -- retry next cycle
	else
		log("saved all-time records")
	end
end

-- Fold online players' live values into the all-time records (max wins). Only players who ever earned
-- something get a record, so brand-new zero players never appear on the boards.
local function mergeLiveIntoRecords(entries)
	for _, e in entries do
		local key = tostring(e.userId)
		local r = records[key]
		if r == nil and (e.cash > 0 or e.totalValue > 0 or e.found > 0 or e.restored > 0) then
			r = { name = e.name, cash = 0, totalValue = 0, itemName = "", found = 0, restored = 0 }
			records[key] = r
		end
		if r then
			r.name = e.name
			for _, field in { "found", "restored" } do
				if e[field] > r[field] then
					r[field] = e[field]
					recordsDirty = true
				end
			end
			if e.cash > r.cash then
				r.cash = e.cash
				recordsDirty = true
			end
			if e.totalValue > r.totalValue then
				r.totalValue = e.totalValue
				r.itemName = e.bestItem
				recordsDirty = true
			end
		end
	end
end

-- All-time standings built from the records (online and offline players alike).
local function combinedEntries(): { { [string]: any } }
	local list = {}
	for key, r in records do
		local userId = tonumber(key)
		if userId then
			table.insert(list, {
				name = r.name,
				userId = userId,
				cash = r.cash,
				totalValue = r.totalValue,
				bestItem = r.itemName,
				found = r.found,
				restored = r.restored,
			})
		end
	end
	return list
end

-- Find the board models by attribute, wherever the team has moved them. Cached between refreshes.
local function findBoards()
	local found = {}
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") then
			local t = d:GetAttribute("LeaderboardType")
			if type(t) == "string" and BOARD_TYPES[t] then
				found[t] = d
			end
		end
	end
	return found
end

-- Headshot thumbnail for a userId, cached once rendered. Not-ready thumbnails are retried next refresh.
local function avatarFor(userId: number): string
	if avatarCache[userId] then
		return avatarCache[userId]
	end
	local ok, content, isReady = pcall(function()
		return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
	end)
	if ok and isReady and type(content) == "string" then
		avatarCache[userId] = content
		return content
	end
	return "" -- still rendering (or failed): retried on the next refresh
end

-- The sell value of one inventory item (same math the economy uses, no wish/tip bonus).
local function itemValue(item: any): number
	if type(item) ~= "table" then
		return 0
	end
	local def = Items[item.itemId]
	if def == nil then
		return 0
	end
	return Formulas.sellPrice(item.itemId, item.stars, item.golden) or 0
end

-- One entry per online player with loaded data: cash, their TOTAL shop value (every item summed),
-- and the name of their single most valuable item (shown as the row's sub-line).
local function collectEntries(): { { [string]: any } }
	local entries = {}
	for _, player in Players:GetPlayers() do
		local data = DataService and DataService.Get(player)
		if data then
			local totalValue, bestValue, bestItem = 0, 0, ""
			if type(data.inventory) == "table" then
				for _, item in data.inventory do
					local v = itemValue(item)
					totalValue += v
					if v > bestValue then
						bestValue = v
						local def = Items[item.itemId]
						bestItem = if def then def.name else ""
					end
				end
			end
			table.insert(entries, {
				name = player.DisplayName,
				userId = player.UserId,
				cash = data.cash or 0,
				totalValue = totalValue,
				bestItem = bestItem,
				found = LeaderboardService.CountFound(data.collection),
				restored = if type(data.stats) == "table" then num(data.stats.restored) else 0,
			})
		end
	end
	return entries
end

-- Write the top N of a board type's metric into one board's rows (BOARD_TYPES says which field and sub line).
-- Entries with a value above 0 for `metric`, best first. Pure (tests call it).
function LeaderboardService.Ranked(entries: { { [string]: any } }, metric: string): { { [string]: any } }
	local sorted = {}
	for _, e in entries do
		if (tonumber(e[metric]) or 0) > 0 then
			table.insert(sorted, e)
		end
	end
	table.sort(sorted, function(a, b)
		return a[metric] > b[metric]
	end)
	return sorted
end

-- { [userId] = place } for the first `n` of a ranked list (1 = the best).
function LeaderboardService.TopIds(sorted: { { [string]: any } }, n: number): { [number]: number }
	local top = {}
	for i = 1, math.min(n, #sorted) do
		top[tonumber(sorted[i].userId) or 0] = i
	end
	return top
end

-- Leaderboard titles (Sean 2026-12-09): every online player in a board's top Titles.LeaderTop gets that board's title
-- attribute set to their PLACE (1-5; Config/Titles.Special `board`), everyone else loses it; ProgressionService puts the
-- title on ("📖 #1 Collector"), redraws it when the place changes and takes it off when they drop out.
-- Worked out from the same all-time records the boards show, even when a board's model isn't in the place.
local function updateTitles(entries)
	for _, def in TitleConfig.Special do
		local boardDef = def.board and BOARD_TYPES[def.board]
		if boardDef and def.attribute then
			local top = LeaderboardService.TopIds(LeaderboardService.Ranked(entries, boardDef.metric), TitleConfig.LeaderTop or 5)
			for _, player in Players:GetPlayers() do
				local was = player:GetAttribute(def.attribute)
				local place = top[player.UserId]
				if place ~= was then
					player:SetAttribute(def.attribute, place)
					if place and was == nil then
						Remotes.Notify:FireClient(player, "Good", `🏆 You're #{place} on a leaderboard! New title: {def.icon or ""} #{place} {def.rankText or def.text}. Wear it from the Titles menu.`)
					end
				end
			end
		end
	end
end

local function updateBoard(board: Model?, entries, boardDef): { any }?
	if board == nil then
		return nil
	end
	local metric: string = boardDef.metric
	local display = board:FindFirstChild("Board") and board.Board:FindFirstChild("Display")
	if display == nil then
		return nil
	end

	local sorted = LeaderboardService.Ranked(entries, metric)

	for i = 1, ROW_COUNT do
		local row = display:FindFirstChild("Row" .. i)
		if row == nil then
			continue
		end
		local entry = sorted[i]
		if entry == nil then
			row.Visible = false
			continue
		end
		row.Visible = true
		local avatar = row:FindFirstChild("Avatar")
		local name = row:FindFirstChild("Name")
		local sub = row:FindFirstChild("Sub")
		local value = row:FindFirstChild("Value")
		if avatar then
			avatar.Image = avatarFor(entry.userId)
		end
		if name then
			name.Text = entry.name
		end
		if sub then
			if boardDef.sub == "bestItem" then
				sub.Text = if entry.bestItem ~= "" then "Best: " .. entry.bestItem else "-"
			elseif boardDef.sub == "bookPercent" then
				sub.Text = `{math.floor(100 * entry.found / math.max(BOOK_TOTAL, 1))}% of the book`
			else
				sub.Text = ""
			end
		end
		if value then
			value.Text = LeaderboardService.FormatValue(metric, entry[metric])
		end
	end
	return sorted
end

-- A podium avatar could not be built (web fetch failed): forget this lineup so the next refresh rebuilds it,
-- instead of leaving the podium empty until the top 3 change. Only if no newer lineup replaced it meanwhile.
local function retryPodiums(state, token: number)
	if state and state.token == token then
		state.userIds = {}
	end
end

-- Build one podium NPC: a physical copy of the player's avatar, anchored, dancing, with a name tag.
local function buildPodiumNPC(board: Model, podium: BasePart, entry, rank: number, danceIndex: number, token: number)
	local state = podiumState[board:GetAttribute("LeaderboardType")]
	if state and state.token ~= token then
		return -- a newer refresh already replaced this podium lineup; abandon
	end

	local desc = descCache[entry.userId]
	if desc == nil then
		local ok, d = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(entry.userId)
		end)
		if not ok or d == nil then
			log("avatar fetch failed for", entry.userId, "-", tostring(d))
			retryPodiums(state, token)
			return
		end
		descCache[entry.userId] = d
		desc = d -- 2026-12-06 fix: without this the FIRST build for every player failed ("Argument 1 missing or nil")
	end

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or model == nil then
		log("avatar build failed for", entry.userId, "-", tostring(model))
		retryPodiums(state, token)
		return
	end
	if state and state.token ~= token then
		model:Destroy()
		return
	end

	model.Name = "PodiumAvatar" .. entry.userId

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		model:Destroy()
		return
	end
	-- hide Roblox's own name / health label above the head too
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = true
	end

	-- stand on the podium, facing the board it belongs to
	local boardPart = board:FindFirstChild("Board")
	local podiumTop = podium.CFrame.Position + Vector3.new(0, podium.Size.Y / 2, 0)
	local facePos = if boardPart then boardPart.Position else podium.CFrame.Position
	local flatTarget = Vector3.new(facePos.X, podiumTop.Y, facePos.Z)
	-- PodiumsFaceOut (museum boards): the podiums stand IN FRONT of the board, so the avatars face the same way as
	-- the board (toward the visitors) instead of turning their backs to them.
	if board:GetAttribute("PodiumsFaceOut") == true and boardPart then
		local look = boardPart.CFrame.LookVector
		flatTarget = podiumTop + Vector3.new(look.X, 0, look.Z) * 10
	end
	model:PivotTo(CFrame.lookAt(podiumTop + Vector3.new(0, 2.9, 0), flatTarget))

	-- dance forever (Roblox's default emote dances, already used by our Townsfolk NPCs)
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. tostring(DANCE_ANIM_IDS[((danceIndex - 1) % #DANCE_ANIM_IDS) + 1])
	local track = animator:LoadAnimation(anim)
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play()

	-- No name above the avatar (2026-12-06, Sean: the always-on-top "#1 name" tag showed through walls from across the
	-- town and annoyed players). The board rows already show the names; the podium shows the rank number.
	model.Parent = board
end

-- Keep the podium lineup matching the top 3 of a board. Rebuilt only when the occupants change,
-- so the avatar web fetches don't run every refresh.
local function updatePodiums(boardType: string, board: Model, sorted)
	if board == nil then
		return
	end
	local podiums = {}
	for _, c in board:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("PodiumIndex") then
			table.insert(podiums, c)
		end
	end
	table.sort(podiums, function(a, b)
		return (a:GetAttribute("PodiumIndex") :: number) < (b:GetAttribute("PodiumIndex") :: number)
	end)

	local topIds = {}
	for i = 1, math.min(PODIUM_COUNT, #podiums, #sorted) do
		table.insert(topIds, sorted[i].userId)
	end

	local state = podiumState[boardType]
	if state and table.concat(state.userIds, ",") == table.concat(topIds, ",") then
		return -- same lineup, nothing to do
	end

	-- lineup changed: clear the old avatars and rebuild
	for _, c in board:GetChildren() do
		if string.match(c.Name, "^PodiumAvatar%d") then
			c:Destroy()
		end
	end
	local token = if state then state.token + 1 else 1
	podiumState[boardType] = { userIds = topIds, token = token }

	for i, userId in topIds do
		local entry = sorted[i]
		if entry then
			task.spawn(buildPodiumNPC, board, podiums[i], entry, i, i, token)
		end
	end
end

function LeaderboardService.Init(services)
	DataService = services.DataService
	if DataService == nil then
		warn("[LeaderboardService] DataService missing, boards will only show saved records")
	end
	log("Init")
end

function LeaderboardService.Start()
	task.spawn(function()
		loadRecords()
		while true do
			local ok, err = pcall(function()
				mergeLiveIntoRecords(collectEntries())
				local entries = combinedEntries()
				local found = findBoards()
				local foundNames = {}
				for _, boardType in BOARD_ORDER do
					table.insert(foundNames, boardType .. (if found[boardType] then "" else " (missing)"))
				end
				local foundText = table.concat(foundNames, ", ")
				if foundText ~= lastFoundText then
					lastFoundText = foundText
					log("boards:", foundText)
				end
				updateTitles(entries)
				for _, boardType in BOARD_ORDER do
					boards[boardType] = found[boardType]
					if boards[boardType] then
						local sorted = updateBoard(boards[boardType], entries, BOARD_TYPES[boardType])
						if sorted then
							updatePodiums(boardType, boards[boardType], sorted)
						end
					end
				end
			end)
			if not ok then
				warn("[LeaderboardService] refresh failed:", err)
			end
			if recordsDirty then
				recordsDirty = false
				task.spawn(saveRecords) -- off the refresh loop: a slow save never delays the boards
			end
			task.wait(UPDATE_INTERVAL)
		end
	end)
	log("Start, refreshing every " .. UPDATE_INTERVAL .. "s, all-time records kept in " .. STORE_NAME)
end

return LeaderboardService