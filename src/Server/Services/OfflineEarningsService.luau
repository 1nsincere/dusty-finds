-- OfflineEarningsService.luau
-- Purpose: the Offline Earnings pass (Sean 2026-12-08, Ace OK; docs/05 K, Config.Monetization OfflineEarnings). When an owner
-- comes back, the shop pays offlineShare (25%) of the normal price for every customer who would have come while they were
-- away (CustomerService.SpawnInterval), from the items on their shelves. Items stay on the shelves. The time away counts from
-- offlineMinSeconds, up to offlineMaxSeconds. The cash and `lastOnline = 0` are saved together (DataService.CommitReward), so a
-- second join without a new leave never pays twice.
-- Owner: Dev 3 (Sean) with Dev 1 (Ace). Depends on: DataService (lastOnline, v18), EconomyService (AddCash), InventoryService
-- (Get, SalePrice), DisplayService (GetAvailable), CustomerService (SpawnInterval), MonetizationService (Has). No remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local Analytics = require(script.Parent.Parent.Lib.Analytics)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)

local OfflineEarningsService = {}
local DEBUG = game:GetService("RunService"):IsStudio()
local log = Log.new("OfflineEarningsService", DEBUG)

local DataService, EconomyService, InventoryService, DisplayService, CustomerService, MonetizationService = nil, nil, nil, nil, nil, nil

-- Wait a moment after the profile loads: the join-time pass re-check (MonetizationService.CheckOwnedPasses) can grant a pass
-- bought on the website, and the player sees the message after the loading screen.
local JOIN_DELAY = 8

local function pass()
	return Monetization.BY_PASS.OfflineEarnings
end

-- What the shop earned while away. Pure maths on what is passed in, so tests can call it directly.
-- awaySeconds: time since the last leave. interval: seconds between customers. prices: the sale price of each item on the
-- shelves. Returns cash (integer >= 0), customers (whole number), countedSeconds.
function OfflineEarningsService.Compute(awaySeconds: number, interval: number, prices: { number }): (number, number, number)
	local cfg = pass()
	if type(awaySeconds) ~= "number" or awaySeconds ~= awaySeconds or awaySeconds < (cfg.offlineMinSeconds or 0) then
		return 0, 0, 0
	end
	if type(interval) ~= "number" or interval ~= interval or interval <= 0 or #prices == 0 then
		return 0, 0, 0
	end
	local counted = math.min(awaySeconds, cfg.offlineMaxSeconds or 0)
	local customers = math.floor(counted / interval)
	local sum = 0
	for _, price in prices do
		sum += price
	end
	local average = sum / #prices
	local cash = math.max(0, math.floor(customers * average * (cfg.offlineShare or 0) + 0.5))
	return cash, customers, counted
end

local function shelfPrices(player: Player): { number }
	local prices = {}
	for _, entry in DisplayService.GetAvailable(player) do
		local item = InventoryService.Get(player, entry.uid)
		if item then
			local price = InventoryService.SalePrice(player, item, false)
			if type(price) == "number" and price > 0 then
				table.insert(prices, price)
			end
		end
	end
	return prices
end

local function minutesText(seconds: number): string
	local minutes = math.floor(seconds / 60)
	if minutes >= 60 then
		local hours, rest = minutes // 60, minutes % 60
		return if rest > 0 then `{hours} h {rest} min` else `{hours} h`
	end
	return `{minutes} min`
end

-- Pays the player for their time away (once). `now` is for tests. Returns cash paid (0 = nothing).
function OfflineEarningsService.Collect(player: Player, now: number?): number
	if not MonetizationService or not MonetizationService.Has(player, "OfflineEarnings") then
		return 0
	end
	local last = DataService.GetValue(player, "lastOnline")
	if type(last) ~= "number" or last <= 0 then
		return 0
	end
	local away = (now or os.time()) - last
	local prices = shelfPrices(player)
	local cash, customers, counted = OfflineEarningsService.Compute(away, CustomerService.SpawnInterval(player), prices)
	if cash <= 0 then
		if away >= (pass().offlineMinSeconds or 0) and #prices == 0 and Validate.isPlayer(player) then
			Remotes.Notify:FireClient(player, "Info", "Your shelves were empty while you were away. Fill them before you leave to earn offline!")
		end
		return 0
	end
	local ok = DataService.CommitReward(player, function()
		if not EconomyService.AddCash(player, cash, "Offline") then
			return false, "saveFailed"
		end
		if not DataService.Set(player, "lastOnline", 0) then
			return false, "saveFailed"
		end
		return true
	end)
	if ok ~= true then
		log.warn(`{player.Name}: saving offline earnings of {cash} failed`)
		return 0
	end
	log.info(`{player.Name} earned {cash} offline ({customers} customers in {counted} s)`)
	Analytics.Event(player, "OfflineEarnings", cash, tostring(customers))
	if Validate.isPlayer(player) then
		Remotes.Notify:FireClient(player, "Info",
			`Welcome back! While you were away ({minutesText(counted)}), {customers} customers shopped: +${cash}`)
	end
	return cash
end

function OfflineEarningsService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	InventoryService = services.InventoryService
	DisplayService = services.DisplayService
	CustomerService = services.CustomerService
	MonetizationService = services.MonetizationService
	log.info("Init")
end

function OfflineEarningsService.Start()
	DataService.OnPlayerLoaded(function(player)
		task.delay(JOIN_DELAY, function()
			if player.Parent and DataService.IsLoaded(player) then
				local ok, err = pcall(OfflineEarningsService.Collect, player)
				if not ok then
					log.warn(`{player.Name}: {tostring(err)}`)
				end
			end
		end)
	end)
	log.info("Start")
end

return OfflineEarningsService
