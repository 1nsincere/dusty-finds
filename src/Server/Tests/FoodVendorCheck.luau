-- Owner: Ace. Isolated tests. Uses fake cash, characters, Tools, clock and network.
local FoodVendorCheck = {}

function FoodVendorCheck.run(service, catalog)
	service = service or require(script.Parent.Parent.Services.FoodVendorService)
	catalog = catalog or require(game:GetService("ReplicatedStorage").Shared.Config.FoodVendors)
	local count = 0
	local function check(ok, reason)
		assert(ok, reason)
		count += 1
	end

	local a = { cash = 8, character = {}, near = true, loaded = true }
	local b = { cash = 1, character = {}, near = true, loaded = true }
	local nextId, clock, grants, debits, refunds = 0, 0, 0, 0, 0
	local fails, pending, lastTool = nil, {}, nil
	local api = service.new({
		catalog = catalog,
		now = function() return clock end,
		id = function() nextId += 1; return tostring(nextId) end,
		character = function(p) return p.character end,
		loaded = function(p) return p.loaded end,
		near = function(p) return p.near end,
		cash = function(p) return p.cash end,
		spend = function(p, price) debits += 1; p.cash -= price; return true end,
		refund = function(p, price) refunds += 1; p.cash += price; return true end,
		stage = function(_, _, token)
			if fails == "stage" then return nil end
			lastTool = { token = token }
			return lastTool
		end,
		activate = function(_, _, t)
			if fails == "activate" then return false end
			t.enabled = true
			grants += 1
			return true
		end,
		destroy = function(t) t.destroyed = true end,
		equipped = function(_, t) return t.enabled and t.equipped and not t.destroyed end,
		watchUnequip = function(t, callback)
			t.unequip = callback
			return function() t.unequip = nil end
		end,
		delay = function(_, callback) table.insert(pending, callback) end,
		send = function() end,
	})
	local function quote(p) return api.Quote(p, "Fishball", "FishballSkewer") end
	check(api.Quote(a, "Taho", "FishballSkewer").reason == "invalid", "unknown vendor")
	check(api.Quote(a, "Fishball", "Taho").reason == "invalid", "unknown food")
	a.near = false
	check(quote(a).reason == "tooFar", "distant quote")
	a.near = true
	local q = quote(a)
	a.near = false
	check(api.Buy(a, q.id).reason == "tooFar" and debits == 0, "distance rechecked")
	a.near = true
	q = quote(a)
	clock += 20
	check(api.Buy(a, q.id).reason == "expired" and debits == 0, "quote expiry")
	q = quote(b)
	check(api.Buy(b, q.id).reason == "insufficient" and b.cash == 1, "insufficient cash")
	a.loaded = false
	check(quote(a).reason == "unavailable", "unloaded profile")
	a.loaded = true
	fails = "stage"
	q = quote(a)
	check(api.Buy(a, q.id).reason == "grantFailed" and debits == 0, "failed staging")
	fails = "activate"
	q = quote(a)
	local failed = api.Buy(a, q.id)
	check(failed.reason == "grantFailed" and lastTool.destroyed and a.cash == 8 and refunds == 1, "post-debit refund")
	check(api.Buy(a, q.id) == failed and refunds == 1 and debits == 1, "no second refund")
	fails = nil
	q = quote(a)
	check(api.Buy(b, q.id).reason == "invalidQuote", "foreign quote")
	local bought = api.Buy(a, q.id)
	check(bought.ok and a.cash == 6 and grants == 1, "purchase")
	check(api.Buy(a, q.id) == bought and debits == 2 and grants == 1, "duplicate confirmation")
	check(quote(a).reason == "capacity", "one item capacity")
	local food = lastTool
	check(not api.Eat(a, food.token).ok, "requires equip")
	food.equipped = true
	check(not api.Eat(b, food.token).ok, "foreign food")
	check(api.Eat(a, food.token).ok and not api.Eat(a, food.token).ok, "single active use")
	food.equipped = false
	food.unequip()
	pending[1]()
	check(not food.destroyed, "unequip preserves food")
	food.equipped = true
	check(api.Eat(a, food.token).ok, "use again after cancellation")
	pending[2]()
	check(food.destroyed and not api.Eat(a, food.token).ok, "consume once")
	q = quote(a)
	check(api.Buy(a, q.id).ok, "purchase after eating")
	food = lastTool
	food.equipped = true
	check(api.Eat(a, food.token).ok, "reset during eating")
	api.Clear(a)
	a.character = {}
	pending[3]()
	check(food.destroyed and a.cash == 4 and b.cash == 1, "reset keeps debit and leaves other player alone")
	q = quote(a)
	a.character = {}
	check(not api.Buy(a, q.id).ok and a.cash == 4, "stale character")
	return count
end

return FoodVendorCheck
