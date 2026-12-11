-- RemoteGuard.luau (ServerScriptService.Server.Lib.RemoteGuard)
-- Purpose: standard admission for client requests with fixed, cheap argument checks.
-- Owner: Dev 1 (Ace). Depends on: Lib.Validate.
-- Call sites pass a static remote name; refusal logs never interpolate player data or payloads.

local Players = game:GetService("Players")
local Validate = require(script.Parent.Validate)
local IS_STUDIO = game:GetService("RunService"):IsStudio()
local REFUSAL_LOG_INTERVAL = 5

local RemoteGuard = {}
local nextRefusalLogAt = -math.huge

-- Names come from server call sites. Bound diagnostic memory separately from admission.
local MAX_CHANNELS = 64
local MAX_PLAYERS = 256
local COUNT_CAP = 9007199254740991
local totals: { [string]: number } = {}
local byUserId: { [number]: { [string]: number } } = {}
local trackedChannels = 0
local trackedPlayers = 0
local untrackedChannels = 0

local function increment(n: number): number
	return if n < COUNT_CAP then n + 1 else n
end

local function countRefusal(player: Player, remoteName: string)
	if type(remoteName) ~= "string" or #remoteName > 64 then
		untrackedChannels = increment(untrackedChannels)
		return
	end
	local count = totals[remoteName]
	if count == nil then
		if trackedChannels >= MAX_CHANNELS then
			untrackedChannels = increment(untrackedChannels)
			return
		end
		trackedChannels += 1
	end
	totals[remoteName] = increment(count or 0)

	if not Validate.isPlayer(player) then
		return
	end
	local userId = player.UserId
	if type(userId) ~= "number" then
		return
	end
	local counters = byUserId[userId]
	if counters == nil then
		if trackedPlayers >= MAX_PLAYERS then
			return
		end
		counters = {}
		byUserId[userId] = counters
		trackedPlayers += 1
	end
	counters[remoteName] = increment(counters[remoteName] or 0)
end

Players.PlayerRemoving:Connect(function(player)
	local userId = player.UserId
	if byUserId[userId] ~= nil then
		byUserId[userId] = nil
		trackedPlayers -= 1
	end
end)

-- Server diagnostics only. Returned tables can be changed without affecting live counters.
function RemoteGuard.getRefusalCounts(userId: number?)
	local counters = if userId ~= nil then byUserId[userId] else nil
	return {
		totals = table.clone(totals),
		player = if counters then table.clone(counters) else {},
		trackedPlayers = trackedPlayers,
		untrackedChannels = untrackedChannels,
	}
end

local function refuse(player: Player, remoteName: string, reason: string, counterName: string?): boolean
	countRefusal(player, counterName or remoteName)
	if IS_STUDIO then
		local now = os.clock()
		if now >= nextRefusalLogAt then
			nextRefusalLogAt = now + REFUSAL_LOG_INTERVAL
			warn(("[RemoteGuard] %s refused: %s"):format(remoteName, reason))
		end
	end
	return false
end

function RemoteGuard.allow(player: Player, remoteName: string, maxPerSecond: number, validPayload: boolean, counterName: string?): boolean
	if not validPayload then
		return refuse(player, remoteName, "invalid payload", counterName)
	end
	if not Validate.rateLimit(player, remoteName, maxPerSecond) then
		return refuse(player, remoteName, "rate limited", counterName)
	end
	return true
end

function RemoteGuard.isUid(value: any): boolean
	return Validate.isString(value, 64) and string.match(value, "^[%w%-]+$") ~= nil
end

return RemoteGuard
