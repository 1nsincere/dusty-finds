-- HaggleCheck.luau
-- Purpose: verify server offer decisions with isolated customer records.
-- Owner: Dev 3 (Sean). Depends on a fresh CustomerNpcService fixture.

local HaggleCheck = {}

function HaggleCheck.run(service)
	assert(service, "Provide a fresh detached CustomerNpcService to HaggleCheck.run")
	local root = Instance.new("Folder")
	local lines = {}
	local passed, failed = 0, 0
	local function check(name, condition)
		table.insert(lines, (if condition then "PASS " else "FAIL ") .. name)
		if condition then passed += 1 else failed += 1 end
	end
	local ok, err = xpcall(function()
		local shopA, shopB = {}, {}
		local records = { [shopA] = {}, [shopB] = {} }
		local npcs, releases, departures = {}, {}, {}
		local price, checkout, payout = 45, 0, 0
		service.Init({
			PlotService = { GetPlot = function() return nil end },
			InventoryService = {
				Get = function(_, uid) return { itemId = uid, stars = 3 } end,
				SalePrice = function() return price end,
			},
			CustomerService = {
				GetCustomers = function(shop) return records[shop] end,
				PatienceMult = function() return 1 end,
				SetPriceMult = function(shop, id, mult) records[shop][id].priceMult = mult end,
				SetNoTip = function(shop, id) records[shop][id].noTip = true end,
				Checkout = function() checkout += 1 end,
				Leave = function(shop, id, reason)
					local record = assert(records[shop][id], "duplicate removal")
					releases[id] = (releases[id] or 0) + (if record.uid then 1 else 0)
					departures[id] = reason
					records[shop][id] = nil
					service._removeNpc(npcs[id], reason)
				end,
			},
			EconomyService = { AddCash = function() payout += 1 end },
		})
		local function add(shop, id, typeId, discount)
			local model = Instance.new("Model")
			model.Parent = root
			local npc = { id = id, player = shop, typeId = typeId, model = model,
				customerFolder = root, haggleOpen = true, haggle = discount, atCounter = true }
			npcs[id] = npc
			service._npcs[id] = npc
			records[shop][id] = { uid = id }
			service._joinQueue(npc)
			local quote = service._quoteHaggle(npc)
			assert(quote, "fixture quote missing")
			service._publishHaggle(npc, quote)
			return npc, quote
		end
		local function roll(value) return { NextNumber = function() return value end } end
		local a, quote = add(shopA, "a", "Grandpa", 0.10)
		local nextA, nextQuote = add(shopA, "next", "Collector", 0.10)
		local b, bQuote = add(shopB, "b", "Teen", 0.20)
		check("quote uses round-half-up cashier rounding", quote.regular == 45 and quote.offered == 41)
		check("all type defaults match the existing factor", service._declineChance("Kid", 0.1) == 0.1 * 0.8
			and service._declineChance("Grandpa", 0.15) == 0.15 * 0.8
			and service._declineChance("Collector", 0.05) == 0.05 * 0.8
			and service._declineChance("Teen", 0.20) == 0.20 * 0.8)
		check("exact decline threshold stays at full price without tip",
			service._resolveHaggle(shopA, a, quote, false, roll(0.10 * 0.8))
			and records[shopA].a.noTip and records[shopA].a.priceMult == nil and a.model:GetAttribute("HaggleQuote") == nil)
		check("one decision per offer", not service._resolveHaggle(shopA, a, quote, true, roll(0)))
		check("other shop cannot answer the offer and its own offer is intact",
			not service._resolveHaggle(shopB, a, quote, true, roll(0)) and b.haggleQuote == bQuote)
		check("non-front action is rejected", not service._resolveHaggle(shopA, nextA, nextQuote, true, roll(0)))
		check("below the Teen threshold leaves once", service._resolveHaggle(shopB, b, bQuote, false, roll(0.15))
			and departures.b == "haggled" and releases.b == 1 and service._queueIndex(b) == nil)
		local successor, successorQuote = add(shopB, "successor", "Grandpa", 0.10)
		check("stale action cannot resolve successor offer",
			not service._resolveHaggle(shopB, b, bQuote, true, roll(0)) and successor.haggleQuote == successorQuote)
		local tail = add(shopB, "tail", "Teen", 0.20)
		check("refusal releases the reservation and advances the next index once",
			service._resolveHaggle(shopB, successor, successorQuote, false, roll(0))
			and releases.successor == 1 and service._queueIndex(tail) == 1
			and not service._resolveHaggle(shopB, successor, successorQuote, false, roll(0)))
		local old = tail.haggleQuote
		price = 51
		check("changed price replaces quote and rejects old action",
			not service._resolveHaggle(shopB, tail, old, true, roll(0)) and tail.haggleQuote.regular == 51
			and tail.haggleQuote.offered == 41 and records[shopB].tail.priceMult == nil)
		check("accept applies only the server-held discount",
			service._resolveHaggle(shopB, tail, tail.haggleQuote, true, roll(0))
			and records[shopB].tail.priceMult == 0.8)
		local expired, expQuote = add(shopB, "expired", "Kid", 0.1)
		service._removeNpc(tail, "rigMissing")
		expired.waitedForService = 54
		check("expiry invalidates pending offer before deciding",
			not service._resolveHaggle(shopB, expired, expQuote, true, roll(0))
			and departures.expired == "impatient" and releases.expired == 1 and expired.haggleQuote == nil)
		check("no checkout or payout on haggle decisions", checkout == 0 and payout == 0)
	end, debug.traceback)
	root:Destroy()
	if not ok then
		failed += 1
		table.insert(lines, "FAIL " .. tostring(err))
	end
	return lines, passed, failed
end

return HaggleCheck
