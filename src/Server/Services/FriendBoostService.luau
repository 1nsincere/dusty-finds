-- FriendBoostService.luau (ServerScriptService.Server.Services.FriendBoostService)
-- Purpose: the friend boost (Sean, 2026-11-29). Every Roblox friend in your server adds Economy.FriendBoostPerFriend of each customer
-- sale's price as extra cash, up to Economy.FriendBoostMax (InventoryService.CompleteSale asks Fraction). Friendships are checked HERE
-- with Roblox (Player:IsFriendsWith) when players join, cached per pair, and recounted as people join and leave; never from the client.
-- Publishes Player attributes DF_FriendsHere (how many friends are in the server) and DF_FriendBoost (whole percent) for the HUD chip.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Economy, Lib.Log. No remotes, nothing saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)

local FriendBoostService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("FriendBoostService", DEBUG)

local pairs_: { [string]: boolean } = {} -- "lowId:highId" -> friends (cached for the server's life; friendships rarely change mid-game)

-- The boost for this many friends in the server: 5% each, capped (pure, for tests).
function FriendBoostService.FractionFor(friendCount: number): number
	if type(friendCount) ~= "number" or friendCount <= 0 then
		return 0
	end
	return math.min(math.floor(friendCount) * Economy.FriendBoostPerFriend, Economy.FriendBoostMax)
end

-- The boost this player gets right now (0 when no friend is here). Read by InventoryService on every sale.
function FriendBoostService.Fraction(player: any): number
	if typeof(player) ~= "Instance" then
		return 0
	end
	return FriendBoostService.FractionFor(player:GetAttribute("DF_FriendsHere") or 0)
end

local function key(a: number, b: number): string
	return if a < b then `{a}:{b}` else `{b}:{a}`
end

-- Counts each player's friends among the players in the server and publishes it.
local function recount()
	local everyone = Players:GetPlayers()
	for _, p in everyone do
		local count = 0
		for _, other in everyone do
			if other ~= p and pairs_[key(p.UserId, other.UserId)] == true then
				count += 1
			end
		end
		if p:GetAttribute("DF_FriendsHere") ~= count then
			p:SetAttribute("DF_FriendsHere", count)
			p:SetAttribute("DF_FriendBoost", math.floor(FriendBoostService.FractionFor(count) * 100 + 0.5))
		end
	end
end

-- A new player: ask Roblox once per pair (each call can yield, so it runs in its own thread), then recount.
local function onJoin(newcomer: Player)
	newcomer:SetAttribute("DF_FriendsHere", 0)
	newcomer:SetAttribute("DF_FriendBoost", 0)
	for _, other in Players:GetPlayers() do
		if other ~= newcomer then
			local k = key(newcomer.UserId, other.UserId)
			if pairs_[k] == nil then
				local ok, friends = pcall(function()
					return newcomer:IsFriendsWith(other.UserId)
				end)
				pairs_[k] = ok and friends == true
				if pairs_[k] then
					log.info(newcomer.Name, "and", other.Name, "are friends")
				end
			end
		end
	end
	recount()
end

function FriendBoostService.Init(_services)
	log.info("Init")
end

function FriendBoostService.Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onJoin, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(recount) -- after they are gone from GetPlayers
	end)
	log.info(`Start: +{Economy.FriendBoostPerFriend * 100}% per friend in the server, max {Economy.FriendBoostMax * 100}%`)
end

-- Testing (DevTools / tests): pretend these two players are (not) friends, then recount.
function FriendBoostService._setFriends(a: Player, b: Player, friends: boolean)
	pairs_[key(a.UserId, b.UserId)] = friends
	recount()
end

return FriendBoostService
