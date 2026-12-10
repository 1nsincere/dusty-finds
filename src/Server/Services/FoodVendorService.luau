-- Owner: Ace. Server-authoritative session purchases and consumption.
local FoodVendorService = {}

-- Dependencies are injected so tests can exercise the transaction without a profile.
function FoodVendorService.new(deps)
	local sessions = {}
	local api = {}

	local function session(player, character)
		local state = sessions[player]
		if state and state.character ~= character then return nil end
		if not state then
			state = { character = character, receipts = {} }
			sessions[player] = state
		end
		return state
	end

	local function result(kind, id, ok, reason, extra)
		return { kind = kind, id = id, ok = ok, reason = reason, food = extra }
	end

	function api.Quote(player, vendorId, foodId)
		local config = deps.catalog[vendorId]
		if not config or foodId ~= config.id then return result("quote", nil, false, "invalid") end
		local character = deps.character(player)
		if not character or not deps.loaded(player) then return result("quote", nil, false, "unavailable") end
		local state = session(player, character)
		if not state or state.busy or state.refundPending then return result("quote", nil, false, "unavailable") end
		if not deps.near(player, config) then return result("quote", nil, false, "tooFar") end
		if state.food then return result("quote", nil, false, "capacity") end
		for id, receipt in state.receipts do
			if deps.now() >= receipt.expires then state.receipts[id] = nil end
		end
		local quote = { id = deps.id(), vendorId = vendorId, foodId = foodId, price = config.price,
			expires = deps.now() + config.quoteSeconds }
		state.quote = quote
		return result("quote", quote.id, true, nil, { id = foodId, name = config.name, price = config.price })
	end

	function api.Buy(player, quoteId)
		local state = sessions[player]
		local character = deps.character(player)
		if not character or not state or state.character ~= character then return result("buy", quoteId, false, "unavailable") end
		local previous = state.receipts[quoteId]
		if previous then return previous.result end
		if state.busy or state.refundPending then return result("buy", quoteId, false, "unavailable") end
		local quote = state.quote
		if not quote or quote.id ~= quoteId then return result("buy", quoteId, false, "invalidQuote") end

		state.quote = nil
		state.busy = true
		local staged
		local debited = false
		local config = deps.catalog[quote.vendorId]
		local function attempt()
			if not config or config.id ~= quote.foodId or config.price ~= quote.price
				or deps.now() >= quote.expires then return result("buy", quoteId, false, "expired") end
			if not deps.loaded(player) then return result("buy", quoteId, false, "unavailable") end
			if not deps.near(player, config) then return result("buy", quoteId, false, "tooFar") end
			if state.food then return result("buy", quoteId, false, "capacity") end
			local cash = deps.cash(player)
			if type(cash) ~= "number" then return result("buy", quoteId, false, "unavailable") end
			if cash < config.price then return result("buy", quoteId, false, "insufficient") end
			local token = deps.id()
			staged = deps.stage(player, config, token)
			if not staged then return result("buy", quoteId, false, "grantFailed") end
			if deps.character(player) ~= character or sessions[player] ~= state then
				return result("buy", quoteId, false, "unavailable")
			end
			if not deps.spend(player, config.price) then return result("buy", quoteId, false, "insufficient") end
			debited = true
			if not deps.activate(player, character, staged) then return result("buy", quoteId, false, "grantFailed") end
			state.food = { instance = staged, token = token, config = config }
			return result("buy", quoteId, true, nil, { id = config.id, name = config.name })
		end
		local ok, receipt = pcall(attempt)
		if not ok then receipt = result("buy", quoteId, false, "grantFailed") end
		if not receipt.ok then
			if staged then deps.destroy(staged) end
			if debited then
				-- Remove the failed grant first. Debit and compensation use the same live profile,
				-- with no yield. Cache the receipt regardless, so replay cannot refund twice.
				state.refundPending = not deps.refund(player, quote.price)
				if state.refundPending then
					receipt = result("buy", quoteId, false, "refundFailed")
					warn("[FoodVendorService] Food compensation rejected for", player)
				end
			end
		end
		state.busy = false
		state.receipts[quoteId] = { result = receipt, expires = deps.now() + 60 }
		return receipt
	end

	function api.Eat(player, token, useId)
		local state = sessions[player]
		local food = state and state.food
		if not food or food.token ~= token or food.use or deps.character(player) ~= state.character
			or not deps.equipped(state.character, food.instance) then return result("eat", token, false, "notEquipped") end

		local use = {}
		food.use = use
		local function finish(consumed)
			if sessions[player] ~= state or state.food ~= food or food.use ~= use then return end
			food.use = nil
			if use.disconnect then use.disconnect() end
			if consumed then
				state.food = nil
				deps.destroy(food.instance)
			end
			local response = result(if consumed then "eaten" else "cancelled", token, true)
			response.useId = useId
			deps.send(player, response)
		end
		use.disconnect = deps.watchUnequip(food.instance, function() finish(false) end)
		deps.delay(food.config.eatSeconds, function()
			finish(deps.character(player) == state.character and deps.equipped(state.character, food.instance))
		end)
		return result("eat", token, true, nil, { duration = food.config.eatSeconds })
	end

	function api.Clear(player)
		local state = sessions[player]
		if not state then return end
		sessions[player] = nil
		local food = state.food
		if food then
			if food.use and food.use.disconnect then food.use.disconnect() end
			deps.destroy(food.instance)
		end
	end

	return api
end

local api
local data

function FoodVendorService.Init(services)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local HttpService = game:GetService("HttpService")
	local validate = require(script.Parent.Parent.Lib.Validate)
	local catalog = require(ReplicatedStorage.Shared.Config.FoodVendors)
	local remotes = require(ReplicatedStorage.Shared.Remotes)
	local economy = services.EconomyService
	data = services.DataService

	api = FoodVendorService.new({
		catalog = catalog,
		now = os.clock,
		id = function() return HttpService:GenerateGUID(false) end,
		loaded = data.IsLoaded,
		cash = economy.GetCash,
		spend = economy.Spend,
		refund = function(player, price) return economy.AddCash(player, price, "FoodRefund") end,
		character = function(player)
			local char = player.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			return if player.Parent == Players and humanoid and humanoid.Health > 0 then char else nil
		end,
		near = function(player, config)
			local assembly = workspace:FindFirstChild("CanalTownAssembly")
			local carts = assembly and assembly:FindFirstChild("FoodCarts")
			local cart = carts and carts:FindFirstChild(config.cart)
			local sign = cart and cart:FindFirstChild("FoodSign")
			local face = sign and sign:FindFirstChildWhichIsA("SurfaceGui", true)
			if not cart or not cart:IsA("Model") or not sign or not sign:IsA("BasePart") or not face then return false end
			local normal = sign.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face.Face))
			local front = Vector3.new(normal.X, 0, normal.Z)
			if front.Magnitude < 0.99 then return false end
			front = front.Unit
			local box, size = cart:GetBoundingBox()
			if math.abs(front:Dot(box.LookVector)) < 0.99 then return false end
			local at = Vector3.new(box.X, cart:GetPivot().Y + 4, box.Z) + front * (size.Z / 2 + 0.45)
			local root = player.Character:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then return false end
			if (root.Position - at):Dot(front) < -0.45 or not validate.withinDistance(player, at, config.range) then return false end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { player.Character }
			return workspace:Raycast(root.Position, at - root.Position, params) == nil
		end,
		stage = function(player, config, token)
			local folder = ServerStorage:FindFirstChild("FoodTools")
			local template = folder and folder:FindFirstChild(config.id)
			local backpack = player:FindFirstChildOfClass("Backpack")
			if not template or not template:IsA("Tool") or not backpack then return nil end
			local tool = template:Clone()
			tool.Enabled = false
			tool.CanBeDropped = false
			tool:SetAttribute("FoodToken", token)
			local ok = pcall(function() tool.Parent = backpack end)
			if not ok then tool:Destroy(); return nil end
			return tool
		end,
		activate = function(player, character, tool)
			if player.Character ~= character or tool.Parent ~= player:FindFirstChildOfClass("Backpack") then return false end
			tool.Enabled = true
			return true
		end,
		destroy = function(tool) tool:Destroy() end,
		equipped = function(character, tool) return tool.Enabled and tool.Parent == character end,
		watchUnequip = function(tool, callback)
			local connection = tool.Unequipped:Connect(callback)
			return function() connection:Disconnect() end
		end,
		delay = task.delay,
		send = function(player, response) if player.Parent == Players then remotes.FoodVendorResult:FireClient(player, response) end end,
	})
end

function FoodVendorService.Start()
	local players = game:GetService("Players")
	local remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
	local validate = require(script.Parent.Parent.Lib.Validate)
	local function bind(remoteName, handler)
		remotes[remoteName].OnServerEvent:Connect(function(player, first, second, requestId)
			if not validate.isString(first, 64) then return end
			if remoteName == "RequestFoodQuote" and (not validate.isString(second, 64)
				or not validate.isInteger(requestId, 1, 2147483647)) then return end
			if remoteName == "RequestEatFood" and not validate.isInteger(second, 1, 2147483647) then return end
			if not validate.rateLimit(player, remoteName, 4) then return end
			local response = handler(player, first, second)
			if remoteName == "RequestFoodQuote" then response.requestId = requestId end
			if remoteName == "RequestEatFood" then response.useId = second end
			remotes.FoodVendorResult:FireClient(player, response)
		end)
	end

	bind("RequestFoodQuote", api.Quote)
	bind("RequestBuyFood", api.Buy)
	bind("RequestEatFood", api.Eat)
	local function watch(player)
		local function watchCharacter(character)
			local humanoid = character:WaitForChild("Humanoid", 5)
			if humanoid and player.Character == character then
				humanoid.Died:Once(function()
					if player.Character == character then api.Clear(player) end
				end)
			end
		end
		player.CharacterRemoving:Connect(function() api.Clear(player) end)
		player.CharacterAdded:Connect(watchCharacter)
		if player.Character then task.spawn(watchCharacter, player.Character) end
	end
	players.PlayerAdded:Connect(watch)
	for _, player in players:GetPlayers() do watch(player) end
	players.PlayerRemoving:Connect(api.Clear)
	data.OnPlayerReleasing(api.Clear)
end

return FoodVendorService
