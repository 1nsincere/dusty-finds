-- TownNews.luau (ServerScriptService.Server.Lib.TownNews)
-- Purpose: the town's "chismis" (gossip) feed shown on the Chismis Board in Bayan Park (doc 21). Services post one short headline
-- when something worth talking about happens; the last few live in ONE Workspace attribute (JSON) so clients draw the board
-- with no remote and no per-player data. Memory only: a fresh server starts with an empty board (the board fills in with cast gossip).
-- Owner: Dev 1 (Ace). Used by: ShipmentService, CriticService, RobberService, BayanihanService, DoorVisitorService.
-- Depends on: nothing (HttpService for JSON).

local HttpService = game:GetService("HttpService")

local TownNews = {}

local KEEP = 6 -- headlines kept; the board shows up to 5
local MAX_LEN = 90 -- one card's worth of text
local ATTRIBUTE = "ChismisNews"

local items: { { t: string, k: string, at: number } } = {}

-- Adds a headline. kind is a short tag the board uses for the pin colour ("find", "critic", "robber", "bayanihan").
function TownNews.Post(text: string, kind: string?)
	if type(text) ~= "string" or text == "" then
		return
	end
	if #text > MAX_LEN then
		text = string.sub(text, 1, MAX_LEN - 1) .. "…"
	end
	table.insert(items, 1, { t = text, k = kind or "news", at = math.floor(workspace:GetServerTimeNow()) })
	while #items > KEEP do
		table.remove(items)
	end
	local ok, json = pcall(HttpService.JSONEncode, HttpService, items)
	if ok then
		workspace:SetAttribute(ATTRIBUTE, json)
	end
end

-- For tests: what the board would show.
function TownNews.Peek(): { { t: string, k: string, at: number } }
	return table.clone(items)
end

return TownNews
