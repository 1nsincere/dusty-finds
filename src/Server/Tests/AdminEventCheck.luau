-- AdminEventCheck.luau (ServerScriptService.Server.Tests.AdminEventCheck)
-- Purpose: tests the admin events (docs/39_Admin_Events_Plan.md): config, which messages from other servers are followed, what
-- happens when something else is running, Crate Rain (3 boxes each, spots, golden box) and Disco Fever (2 items each, only
-- upgrades). Works on a CLONE of EventService with fake players, so the live event and your profile are never touched.
-- Owner: Dev 3 (Sean). Depends on: EventService, AdminEventService, Events.DiscoFever, Shared.Config.
-- Run: require(game.ServerScriptService.Server.Tests.AdminEventCheck).run()  (or DevTools testAll)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminEventCheck = {}

function AdminEventCheck.run()
	local lines = {}
	local passed, failed = 0, 0
	local function check(label: string, ok: boolean, detail: any?)
		if ok then
			passed += 1
			table.insert(lines, "PASS " .. label)
		else
			failed += 1
			table.insert(lines, "FAIL " .. label .. (if detail ~= nil then ": " .. tostring(detail) else ""))
		end
	end

	local Config = ReplicatedStorage.Shared.Config
	local Events = require(Config.Events)
	local Mutations = require(Config.Mutations)
	local Crates = require(Config.Crates)
	local Items = require(Config.Items)
	local Economy = require(Config.Economy)
	local Admins = require(Config.Admins)
	local rain, disco = Events.List.CrateRain, Events.List.DiscoFever
	local root = ServerScriptService.Server
	local kit = Instance.new("Folder")
	kit.Name = "AdminEventCheckKit"
	kit.Parent = ServerScriptService
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	root.Lib:Clone().Parent = kit
	root.Events:Clone().Parent = kit
	local eventClone = root.Services.EventService:Clone()
	eventClone.Parent = services
	local adminClone = root.Services.AdminEventService:Clone()
	adminClone.Parent = services

	local ok, err = pcall(function()
		-- ===== Config =====
		for id, def in Events.List do
			if def.adminOnly then
				check(`config ({id}): never picked by the daily schedule`, def.weight == 0)
				check(`config ({id}): not sold for Robux`, def.robux == nil and def.productId == nil)
			end
		end
		check("config: Crate Rain gives each player what fits on an empty delivery spot", rain.maxPerPlayer <= Economy.MaxWaitingBoxes)
		local total, price, worth = 0, 0, 0
		local allKnown = true
		for _, entry in rain.crateWeights do
			local crate = Crates[entry[1]]
			allKnown = allKnown and crate ~= nil and crate.price > 0
			if crate then
				total += entry[2]
				price += entry[2] * crate.price
				local value = 0
				for rarity, chance in crate.odds do
					local sum, n = 0, 0
					for _, item in Items do
						if type(item) == "table" and item.rarity == rarity and (crate.pool == nil or table.find(crate.pool, item.id)) then
							sum, n = sum + (item.baseValue or 0), n + 1
						end
					end
					value += if n > 0 then chance / 100 * sum / n else 0
				end
				worth += entry[2] * value * crate.itemCount
			end
		end
		check("config: every Crate Rain crate exists", allKnown)
		table.insert(lines, string.format("INFO Crate Rain: %d boxes per player = $%d of crates, about $%d of items before stars (for balancing)",
			rain.maxPerPlayer, price / total * rain.maxPerPlayer, worth / total * rain.maxPerPlayer))
		check("config: Disco is a known mutation", Mutations.BY_ID[disco.mutation] ~= nil)
		local fromKritiko = false
		for _, rolls in Mutations.ROLLS or {} do
			for key, value in (if type(rolls) == "table" then rolls else {}) do
				fromKritiko = fromKritiko or key == "Disco" or value == "Disco" or (type(value) == "table" and table.find(value, "Disco") ~= nil)
			end
		end
		check("config: Don Kritiko never gives Disco", not fromKritiko)

		-- ===== Fake world =====
		local boxes, locked = {}, {} -- [player] = crates given; delivery spot full
		local reserved, synced = {}, 0
		local Service = require(eventClone)
		Service.Init({
			DataService = {
				GetValue = function(p, path)
					return if path == "level" then p.level elseif path == "inventory" then p.inventory else nil
				end,
				IsLoaded = function()
					return true
				end,
			},
			EconomyService = { AddCash = function()
				return true
			end },
			ShipmentService = {
				DeliveriesLocked = function(p)
					return locked[p] == true
				end,
				GrantCrate = function(p, crateId)
					if p.broken then
						return false, "saveFailed"
					end
					boxes[p] = (boxes[p] or 0) + 1
					return true, nil, { "uid-" .. crateId }
				end,
				MaybeAddTimeCapsule = function()
					return 0
				end,
			},
			InventoryService = {
				Get = function(p, uid)
					return p.inventory[uid]
				end,
				Update = function(p, uid, changes)
					for key, value in changes do
						p.inventory[uid][key] = value
					end
					return true
				end,
			},
			DisplayService = {
				IsReservedAt = function(_, slot)
					return reserved[slot] == true
				end,
				SyncSlots = function()
					synced += 1
				end,
			},
		})
		local function newPlayer(id: number, inventory: any?)
			return { UserId = id, Name = "P" .. id, DisplayName = "P" .. id, level = 1, inventory = inventory or {} }
		end
		local now = 1000 * 2400 + 400

		-- ===== Messages from other servers =====
		local Admin = require(adminClone)
		local adminId = next(Admins)
		local function run(changes: any?)
			local message = { id = "run-1", eventId = "CrateRain", sentAt = now, startsAt = now + 60, userId = adminId }
			for key, value in changes or {} do
				message[key] = value
			end
			return message
		end
		local function refused(label: string, message: any, want: string)
			local fine, reason = Admin.Check(message, now)
			check("message: refused when " .. label, not fine and reason == want, reason)
		end
		check("message: a good one is followed", (Admin.Check(run(), now)))
		check("message: a late one (20 s) still lines up", (Admin.Check(run({ sentAt = now - 20, startsAt = now + 40 }), now)))
		refused("it is not a table", "CrateRain", "shape")
		refused("the sender is not an admin", run({ userId = -5 }), "notAdmin")
		refused("the event doesn't exist", run({ eventId = "Nope" }), "unknown")
		refused("it is a normal mini event", run({ eventId = "RushHour" }), "unknown")
		refused("it is older than a minute", run({ sentAt = now - 61, startsAt = now }), "old")
		refused("it starts before it was sent", run({ startsAt = now - 5 }), "time")
		refused("it starts far in the future", run({ startsAt = now + 4000 }), "time")
		refused("a time is NaN", run({ startsAt = 0 / 0 }), "shape")
		local stranger = { UserId = -5, Name = "Stranger" }
		check("start: a player who is not an admin can't", (Admin.Launch(stranger :: any, "CrateRain", 10, "all")) == false)
		Admin.Init({ EventService = { StartAdmin = function()
			return true
		end } })
		local admin = { UserId = adminId, Name = "Admin" }
		check("start: a normal mini event can't be started this way", (Admin.Launch(admin :: any, "RushHour", 10, "server")) == false)
		check("start: an unknown place (not this / every server) is refused", (Admin.Launch(admin :: any, "CrateRain", 10, "galaxy")) == false)
		check("start: this server only works", (Admin.Launch(admin :: any, "CrateRain", 10, "server")))

		-- ===== When something else runs =====
		Service._reset(Random.new(1), true)
		check("start: a server that is not busy starts its warning", (Service.StartAdmin("CrateRain", now + 60, nil, now)) and Service._state().phase == "Warning")
		check("start: the warning ends at the given moment", math.abs(Service._state().phaseEndsAt - (now + 60)) < 0.01)
		local again, why = Service.StartAdmin("DiscoFever", now + 60, nil, now)
		check("start: not while another admin event is on", not again and why == "adminRunning", why)
		Service._reset(Random.new(1), true)
		Service.StartNow("RushHour", 60)
		check("start: calls off a mini event in its warning", (Service.StartAdmin("CrateRain", now + 60, nil, now)) and Service._state().eventId == "CrateRain")
		Service._reset(Random.new(1), true)
		Service.StartNow("CriticVisit", 60)
		local critic, criticWhy = Service.StartAdmin("CrateRain", now + 60, nil, now)
		check("start: never over Don Kritiko", not critic and criticWhy == "critic" and Service._state().eventId == "CriticVisit", criticWhy)
		Service._reset(Random.new(1), true)
		check("start: a mini event can't come in as an admin event", (Service.StartAdmin("RushHour", now + 60, nil, now)) == false)
		Service.StartAdmin("CrateRain", now - 15, "run-2", now) -- heard 15 s too late
		Service.Tick(now)
		check("start: a late server starts at once and ends with the others",
			Service._state().phase == "Active" and math.abs(Service._state().phaseEndsAt - (now - 15 + rain.lengthSeconds)) < 0.01)

		-- ===== Crate Rain =====
		Service._reset(Random.new(7), true)
		Service.StartAdmin("CrateRain", now, nil, now)
		local t = now
		Service.Tick(t)
		local state = Service._state()
		check("rain: the first box falls at once", #state.boxes == 1)
		check("rain: an almost empty server still gets the minimum", state.rainTotal >= rain.minBoxes and state.rainTotal <= rain.maxBoxes, state.rainTotal)
		local early, earlyWhy = Service.ClaimLostBox(newPlayer(1), 1, t)
		check("rain: a box can't be grabbed while it falls", not early and earlyWhy == "falling", earlyWhy)
		local worstOut, shared = 0, false
		for _ = 1, 170 do
			t += 1
			Service.Tick(t)
			local out, spots = 0, {}
			for _, box in state.boxes do
				if not box.taken then
					out += 1
					shared = shared or spots[box.spot] == true
					spots[box.spot] = true
				end
			end
			worstOut = math.max(worstOut, out)
		end
		check("rain: never more than maxOut boxes lie around", worstOut <= rain.maxOut, worstOut)
		check("rain: never two boxes at one spot", not shared)
		local golden = 0
		for _, box in state.boxes do
			golden += if box.golden then 1 else 0
		end
		check("rain: exactly one golden box", golden == rain.goldenBoxes, golden)
		local ana, ben = newPlayer(1), newPlayer(2)
		for i = 1, 5 do
			Service.ClaimLostBox(ana, i, t)
		end
		check("rain: 3 boxes each, no more", boxes[ana] == rain.maxPerPlayer, boxes[ana])
		check("rain: a box over the limit stays for someone else", (Service.ClaimLostBox(ben, 4, t)) and boxes[ben] == 1)
		check("rain: a taken box is gone", (Service.ClaimLostBox(ben, 4, t)) == false)
		locked[ben] = true
		local full, fullWhy = Service.ClaimLostBox(ben, 5, t)
		check("rain: a full delivery spot: the box stays", not full and fullWhy == "tooManyBoxes" and not state.boxes[5].taken, fullWhy)
		locked[ben] = nil
		ben.broken = true
		Service.ClaimLostBox(ben, 5, t)
		ben.broken = nil
		Service.ClaimLostBox(ben, 5, t)
		Service.ClaimLostBox(ben, 6, t)
		check("rain: a crate that could not be given doesn't count", boxes[ben] == rain.maxPerPlayer, boxes[ben])
		Service.Tick(t + rain.lengthSeconds)
		state = Service._state() -- _state gives a copy
		check("rain: ends on time and cleans up", state.phase == "Idle" and #state.boxes == 0 and state.rainTotal == 0)

		-- ===== Disco Fever =====
		local function shop()
			return {
				a = { itemId = "RubberDuck", state = "Displayed", slot = 1 },
				b = { itemId = "Teacup", state = "Exhibited", slot = 1 },
				c = { itemId = "ToyCar", state = "Displayed", slot = 2 },
				d = { itemId = "ToyCar", state = "Displayed", slot = 3, mutation = "Masterpiece" },
				e = { itemId = "ToyCar", state = "Restored" },
			}
		end
		local function discos(p)
			local n = 0
			for _, item in p.inventory do
				n += if item.mutation == "Disco" then 1 else 0
			end
			return n
		end
		local cara = newPlayer(3, shop())
		check("disco: no rolls before the event", Service.RollDisco(cara, Random.new(1)) == nil)
		Service._reset(Random.new(7), true)
		Service.StartAdmin("DiscoFever", now, nil, now)
		Service.Tick(now)
		reserved[2] = true
		for seed = 1, 200 do
			Service.RollDisco(cara, Random.new(seed))
		end
		check("disco: 2 items each, no more", discos(cara) == disco.maxPerPlayer, discos(cara))
		check("disco: an item a customer is buying is left alone", cara.inventory.c.mutation == nil)
		check("disco: never replaces a better mutation", cara.inventory.d.mutation == "Masterpiece")
		check("disco: items in the bag don't change", cara.inventory.e.mutation == nil)
		check("disco: the shop's slots are refreshed", synced == disco.maxPerPlayer, synced)
		local dan = newPlayer(4, { a = { itemId = "Teacup", state = "Displayed", slot = 1, mutation = "Starlit" } })
		for seed = 1, 200 do
			Service.RollDisco(dan, Random.new(seed))
		end
		check("disco: a lower mutation is upgraded", dan.inventory.a.mutation == "Disco")
		local hits = 0
		for seed = 1, 2000 do
			local p = newPlayer(100 + seed, shop())
			hits += if Service.RollDisco(p, Random.new(seed)) then 1 else 0
		end
		check("disco: the chance is the one in the config", math.abs(hits / 2000 - disco.chance) < 0.04, hits / 2000)
		Service._reset(nil, true)
	end)
	kit:Destroy()
	if not ok then
		check("AdminEventCheck completed", false, err)
	end
	for _, line in lines do
		print("[AdminEventCheck] " .. line)
	end
	print("[AdminEventCheck]", passed, "passed;", failed, "failed")
	return lines, passed, failed
end

return AdminEventCheck
