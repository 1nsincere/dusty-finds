-- AnnounceService.luau (ServerScriptService.Server.Services.AnnounceService)
-- Purpose: dev announcements across ALL servers (Sean 2026-12-06). The admin panel's Announce tab asks AdminService, which calls
-- AnnounceService.Send: the text goes through Roblox's text filter (a Roblox rule, even for admins), then to every player on
-- this server (DevAnnouncement remote) and, for scope "all", to every other server through MessagingService.
-- Other servers check the message again (shape, the sender is in Config/Admins) before showing it. Nothing is saved.
-- Owner: Dev 3 (Sean). Depends on: MessagingService, TextService, Shared.Config (Admins, Announce), Shared.Remotes.

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Admins = require(Shared.Config.Admins)
local Announce = require(Shared.Config.Announce)
local Remotes = require(Shared.Remotes)

local AnnounceService = {}
local DEBUG = game:GetService("RunService"):IsStudio()

local lastSentAt: { [number]: number } = {} -- admin userId -> os.clock() of their last announcement
local seen: { [string]: boolean } = {} -- message ids already shown here (our own message comes back from MessagingService)

local function debugPrint(...)
	if DEBUG then
		print("[AnnounceService]", ...)
	end
end

local function titleFor(userId: number): string
	return Announce.Titles[userId] or Announce.DefaultTitle
end

-- Shows one message on this server. Also the check for messages from other servers: a bad shape or a sender who is
-- not an admin is dropped.
local function deliver(data: any): boolean
	if type(data) ~= "table" or type(data.id) ~= "string" or #data.id > 64 or type(data.userId) ~= "number"
		or type(data.text) ~= "string" or #data.text > Announce.MaxLength * 4 or type(data.name) ~= "string"
		or type(data.displayName) ~= "string" or Announce.Styles[data.style] == nil then
		return false
	end
	if Admins[data.userId] == nil or seen[data.id] then
		return false
	end
	seen[data.id] = true
	Remotes.DevAnnouncement:FireAllClients({
		id = data.id,
		userId = data.userId,
		name = string.sub(data.name, 1, 40),
		displayName = string.sub(data.displayName, 1, 40),
		text = data.text,
		style = data.style,
		title = titleFor(data.userId),
	})
	return true
end

-- admin, raw text, style id, scope ("all" = every server | "server" = only here). Returns ok, a message for the admin.
function AnnounceService.Send(admin: Player, rawText: any, style: any, scope: any): (boolean, string)
	if Admins[admin.UserId] == nil then
		return false, "Not allowed."
	end
	if type(rawText) ~= "string" or Announce.Styles[style] == nil or (scope ~= "all" and scope ~= "server") then
		return false, "Bad announcement."
	end
	local text = string.gsub(string.gsub(rawText, "[%c]", " "), "^%s*(.-)%s*$", "%1")
	local length = utf8.len(text)
	if length == nil or length == 0 then
		return false, "Type a message first."
	elseif length > Announce.MaxLength then
		return false, `Too long: {Announce.MaxLength} characters max.`
	end
	local now = os.clock()
	local last = lastSentAt[admin.UserId]
	if last and now - last < Announce.CooldownSeconds then
		return false, `Wait {math.ceil(Announce.CooldownSeconds - (now - last))} s before the next announcement.`
	end
	-- Roblox rule: text one player writes and others read is filtered first. If the filter fails, nothing is sent.
	local okFilter, filtered = pcall(function()
		local result = TextService:FilterStringAsync(text, admin.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if not okFilter or type(filtered) ~= "string" then
		warn("[AnnounceService] text filter failed:", tostring(filtered))
		return false, "The text filter is busy. Try again in a moment."
	end
	lastSentAt[admin.UserId] = now
	local data = {
		id = HttpService:GenerateGUID(false),
		userId = admin.UserId,
		name = admin.Name,
		displayName = admin.DisplayName,
		text = filtered,
		style = style,
	}
	deliver(data)
	debugPrint(admin.Name, "announced", scope, style, filtered)
	if scope == "server" then
		return true, "📢 Announced on this server."
	end
	local okPublish, err = pcall(function()
		MessagingService:PublishAsync(Announce.Topic, data)
	end)
	if not okPublish then
		warn("[AnnounceService] PublishAsync failed:", tostring(err))
		return true, "📢 Shown on this server, but other servers could not be reached. Try again later."
	end
	return true, "📢 Announced on every server!"
end

function AnnounceService.Init(_services) end

function AnnounceService.Start()
	-- every server listens; our own message comes back too and is skipped (seen)
	task.spawn(function()
		local ok, err = pcall(function()
			MessagingService:SubscribeAsync(Announce.Topic, function(message)
				deliver(message.Data)
			end)
		end)
		if not ok then
			warn("[AnnounceService] SubscribeAsync failed (cross-server announcements off on this server):", tostring(err))
		else
			debugPrint("listening on", Announce.Topic)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSentAt[player.UserId] = nil
	end)
end

return AnnounceService
