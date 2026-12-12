-- AdminEventService.luau (ServerScriptService.Server.Services.AdminEventService)
-- Purpose: admin events (Config/Events entries with adminOnly = true: Crate Rain, Disco Fever; docs/39_Admin_Events_Plan.md).
-- An admin starts one on this server or on EVERY server: the message carries the moment it begins, so all servers start
-- together. EventService runs the event itself. Also keeps the per-player limits of an every-server run in a MemoryStore, so
-- nobody collects twice by switching servers.
-- Owner: Dev 3 (Sean). Depends on: MessagingService, MemoryStoreService, Shared.Config (Admins, Events), EventService.
-- Called by AdminService (it checks the admin first; checked again here).

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Admins = require(ReplicatedStorage.Shared.Config.Admins)
local Events = require(ReplicatedStorage.Shared.Config.Events)

local AdminEventService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("AdminEventService", DEBUG)
local Rules = Events.Admin

local EventService = nil
local seen: { [string]: boolean } = {} -- run ids already handled (our own message comes back from MessagingService)
local lastAllAt = -math.huge -- server time of the last every-server start this server knows of

local REASONS = {
	critic = "Don Kritiko is visiting. Try again when his tour is over.",
	adminRunning = "an admin event is already running.",
	unknown = "unknown event.",
}

function AdminEventService.IsAdminEvent(eventId: any): boolean
	local def = type(eventId) == "string" and Events.List[eventId] or nil
	return def ~= nil and def.adminOnly == true
end

-- Is this run message safe to follow? Pure (AdminEventCheck). Returns ok, reason.
function AdminEventService.Check(run: any, now: number): (boolean, string?)
	if type(run) ~= "table" or type(run.id) ~= "string" or #run.id == 0 or #run.id > 64 or type(run.userId) ~= "number"
		or type(run.startsAt) ~= "number" or type(run.sentAt) ~= "number" then
		return false, "shape"
	end
	if run.startsAt ~= run.startsAt or run.sentAt ~= run.sentAt then
		return false, "shape" -- NaN
	end
	if Admins[run.userId] == nil then
		return false, "notAdmin"
	elseif not AdminEventService.IsAdminEvent(run.eventId) then
		return false, "unknown"
	elseif math.abs(now - run.sentAt) > Rules.MaxMessageAge then
		return false, "old"
	elseif run.startsAt < run.sentAt or run.startsAt > run.sentAt + 600 then
		return false, "time"
	end
	return true, nil
end

local function receive(run: any)
	if type(run) == "table" and type(run.id) == "string" and seen[run.id] then
		return
	end
	local now = workspace:GetServerTimeNow()
	local ok, reason = AdminEventService.Check(run, now)
	if not ok then
		log.warn("ignored a message:", tostring(reason))
		return
	end
	seen[run.id] = true
	lastAllAt = now
	local started, why = EventService.StartAdmin(run.eventId, run.startsAt, run.id)
	log.info("run from another server:", run.eventId, started, why)
end

-- scope = "server" (only here) | "all". Returns ok, a message for the admin.
function AdminEventService.Launch(admin: Player, eventId: any, warningSeconds: number?, scope: any): (boolean, string)
	if Admins[admin.UserId] == nil then
		return false, "Not allowed."
	end
	if not AdminEventService.IsAdminEvent(eventId) or (scope ~= "all" and scope ~= "server") then
		return false, "Can't start: unknown event."
	end
	local def = Events.List[eventId]
	local now = workspace:GetServerTimeNow()
	local all = scope == "all"
	if all and now - lastAllAt < Rules.CooldownSeconds then
		return false, `Wait {math.ceil(Rules.CooldownSeconds - (now - lastAllAt))} s before the next event on every server.`
	end
	local warning = warningSeconds or def.warningSeconds
	if all then
		warning = math.max(warning, Rules.MinWarningAll) -- other servers need a moment to hear about it
	end
	local run = { id = HttpService:GenerateGUID(false), eventId = eventId, sentAt = now, startsAt = now + warning, userId = admin.UserId }
	seen[run.id] = true
	local ok, reason = EventService.StartAdmin(eventId, run.startsAt, if all then run.id else nil)
	if not ok then
		return false, "Can't start: " .. (REASONS[reason or ""] or tostring(reason))
	end
	log.info(admin.Name, "started", eventId, "on", scope)
	if not all then
		return true, `{def.icon} {def.name} starts in {math.floor(warning)} s on this server.`
	end
	lastAllAt = now
	local sent, err = pcall(MessagingService.PublishAsync, MessagingService, Rules.Topic, run)
	if not sent then
		log.warn("PublishAsync failed:", tostring(err))
		return true, `{def.icon} {def.name} starts here, but the other servers could not be reached.`
	end
	return true, `{def.icon} {def.name} starts in {math.floor(warning)} s on every server!`
end

-- ===== Limits shared by all servers of one run =====

local function limitKey(runId: string, kind: string, userId: number): string
	return `{runId}:{kind}:{userId}`
end

local function limits(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(Rules.LimitStore)
end

-- Counts one more `kind` for this player. false = they already have `max` from this run (here or on another server).
-- Yields. If the MemoryStore is down it answers true: the server's own count still holds.
function AdminEventService.Take(runId: string, kind: string, userId: number, max: number): boolean
	local full = false
	local ok, err = pcall(function()
		limits():UpdateAsync(limitKey(runId, kind, userId), function(old)
			local count = tonumber(old) or 0
			full = count >= max
			if full then
				return nil -- leave it as it is
			end
			return count + 1
		end, Rules.LimitSeconds)
	end)
	if not ok then
		log.warn("limit check failed, using this server's own count:", tostring(err))
		return true
	end
	return not full
end

-- Gives one back (the reward could not be handed out). Does not wait.
function AdminEventService.GiveBack(runId: string, kind: string, userId: number)
	task.spawn(function()
		pcall(function()
			limits():UpdateAsync(limitKey(runId, kind, userId), function(old)
				return math.max(0, (tonumber(old) or 0) - 1)
			end, Rules.LimitSeconds)
		end)
	end)
end

function AdminEventService.Init(services)
	EventService = services.EventService
end

function AdminEventService.Start()
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Rules.Topic, function(message)
				receive(message.Data)
			end)
		end)
		if not ok then
			log.warn("SubscribeAsync failed (no events from other servers here):", tostring(err))
		end
	end)
end

return AdminEventService
