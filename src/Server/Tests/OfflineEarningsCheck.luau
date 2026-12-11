-- OfflineEarningsCheck.luau (ServerScriptService.Server.Tests.OfflineEarningsCheck)
-- Purpose: tests OfflineEarningsService (the Offline Earnings pass, Sean 2026-12-08): the maths (share, minimum, 2 h cap, empty
-- shelves) and Collect (only pass owners, pays once, cash + lastOnline saved together, a failed save pays nothing).
-- Owner: Dev 3 (Sean). Uses a fresh copy of the service with fake services, so the live game is untouched.
-- Run while Playing (Server): require(game.ServerScriptService.Server.Tests.OfflineEarningsCheck).run()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local OfflineEarningsCheck = {}

function OfflineEarningsCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local kit = Instance.new("Folder")
	kit.Name = "OfflineEarningsKit"
	ServerScriptService.Server.Lib:Clone().Parent = kit
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Services.OfflineEarningsService:Clone().Parent = services
	kit.Parent = ServerScriptService

	local ok, err = pcall(function()
		local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
		local cfg = Monetization.BY_PASS.OfflineEarnings
		local Off = require(services.OfflineEarningsService)

		-- ===== config =====
		check("config: Offline Earnings is a cash-linked boost: 25%, from 5 min, up to 2 h", cfg ~= nil and cfg.cashLinked == true
			and cfg.offlineShare == 0.25 and cfg.offlineMinSeconds == 300 and cfg.offlineMaxSeconds == 7200)
		local swift = Monetization.BY_PASS.SwiftHands
		check("config: Swift Hands is a cash-linked boost at 1.5x", swift ~= nil and swift.cashLinked == true and swift.stepSpeedMult == 1.5)

		-- ===== Compute (pure maths) =====
		-- 1 h away, a customer every 30 s = 120 customers; average price 100; 25% -> 3000
		check("compute: 1 h, 30 s interval, $100 average -> 120 customers, $3000", (function()
			local cash, customers, counted = Off.Compute(3600, 30, { 50, 150 })
			return cash == 3000 and customers == 120 and counted == 3600
		end)())
		check("compute: capped at 2 h", (function()
			local cash, customers, counted = Off.Compute(10 * 3600, 30, { 100 })
			return counted == 7200 and customers == 240 and cash == 6000
		end)())
		check("compute: under 5 min away pays nothing", Off.Compute(299, 30, { 100 }) == 0)
		check("compute: empty shelves pay nothing", Off.Compute(3600, 30, {}) == 0)
		check("compute: a bad interval pays nothing", Off.Compute(3600, 0, { 100 }) == 0 and Off.Compute(3600, 0 / 0, { 100 }) == 0)
		check("compute: a clock that went backwards pays nothing", Off.Compute(-500, 30, { 100 }) == 0)

		-- ===== Collect (fake services) =====
		local store: { [any]: { [string]: any } } = {}
		local owners: { [any]: boolean } = {}
		local failSave = false
		local inCommit = false
		local fakeDS = {}
		function fakeDS.GetValue(p, path)
			return store[p] and store[p][path]
		end
		function fakeDS.Set(p, path, value)
			if failSave then
				return false
			end
			store[p][path] = value
			return true
		end
		function fakeDS.IsLoaded(p)
			return store[p] ~= nil
		end
		function fakeDS.CommitReward(p, prepare)
			local before = table.clone(store[p])
			inCommit = true
			local accepted = prepare()
			inCommit = false
			if accepted ~= true then
				store[p] = before -- refused: nothing is kept
				return false
			end
			return true
		end
		local paidInCommit = true
		local fakeEconomy = {
			AddCash = function(p, amount, _reason)
				paidInCommit = paidInCommit and inCommit
				store[p].cash += amount
				return true
			end,
		}
		local shelves: { [any]: { { uid: string, price: number } } } = {}
		local fakeDisplay = {
			GetAvailable = function(p)
				local list = {}
				for _, entry in shelves[p] or {} do
					table.insert(list, { uid = entry.uid })
				end
				return list
			end,
		}
		local fakeInventory = {
			Get = function(p, uid)
				for _, entry in shelves[p] or {} do
					if entry.uid == uid then
						return entry
					end
				end
				return nil
			end,
			SalePrice = function(_p, item)
				return item.price
			end,
		}
		local fakeCustomer = { SpawnInterval = function() return 30 end }
		local fakeMonetization = { Has = function(p, id) return id == "OfflineEarnings" and owners[p] == true end }
		Off.Init({ DataService = fakeDS, EconomyService = fakeEconomy, InventoryService = fakeInventory, DisplayService = fakeDisplay,
			CustomerService = fakeCustomer, MonetizationService = fakeMonetization })

		local NOW = 1_000_000
		local function newPlayer(owns: boolean, awaySeconds: number, prices: { number })
			local p = {}
			store[p] = { cash = 0, lastOnline = if awaySeconds > 0 then NOW - awaySeconds else 0 }
			owners[p] = owns
			shelves[p] = {}
			for i, price in prices do
				table.insert(shelves[p], { uid = "u" .. i, price = price })
			end
			return p
		end

		local owner = newPlayer(true, 3600, { 50, 150 })
		check("collect: an owner away 1 h gets $3000", Off.Collect(owner, NOW) == 3000 and store[owner].cash == 3000)
		check("collect: the cash is added inside the save commit", paidInCommit)
		check("collect: lastOnline is cleared with the cash", store[owner].lastOnline == 0)
		check("collect: a second collect pays nothing", Off.Collect(owner, NOW + 60) == 0 and store[owner].cash == 3000)

		local notOwner = newPlayer(false, 3600, { 100 })
		check("collect: no pass, no offline cash", Off.Collect(notOwner, NOW) == 0 and store[notOwner].cash == 0)

		local newbie = newPlayer(true, 0, { 100 })
		check("collect: a first join (lastOnline 0) pays nothing", Off.Collect(newbie, NOW) == 0 and store[newbie].cash == 0)

		local empty = newPlayer(true, 3600, {})
		check("collect: empty shelves pay nothing and keep lastOnline", Off.Collect(empty, NOW) == 0 and store[empty].lastOnline == NOW - 3600)

		local failing = newPlayer(true, 3600, { 100 })
		failSave = true
		check("collect: a failed save pays nothing (cash rolled back)", Off.Collect(failing, NOW) == 0 and store[failing].cash == 0
			and store[failing].lastOnline == NOW - 3600)
		failSave = false
		check("collect: after a failed save the next try still pays", Off.Collect(failing, NOW) == 3000)
	end)
	kit:Destroy()
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test crashed: " .. tostring(err))
	end
	print(`[OfflineEarningsCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return OfflineEarningsCheck
