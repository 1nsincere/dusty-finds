-- WarehouseController.luau
-- Purpose: the Supply Warehouse on Workshop Lane is where crates are bought: its supply counter prompt opens Sean's Supply screen.
-- Owner: Dev 1 (Ace) with Dev 3's ShopController. Depends on: ShopController.OpenSupply, the counter in Studio at
-- Workspace.Environment.Districts.Warehouse.SupplyCounter (a Part) with child ProximityPrompt "SupplyPrompt".
-- Client only. The server enforces the same distance on RequestBuyCrate (ShipmentService.IsNearSupply), so this file cannot be abused.

local WarehouseController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local others: { [string]: any } = {}
local preloadedBoxes = false

-- Phase 3.2 (perf plan): the crate meshes (Assets.Boxes) preload here, on first approach to the Warehouse, instead
-- of at join (they used to preload in ShopController.Start): a player who never buys crates never downloads them.
-- This controller itself loads lazily on approach (Main LAZY triggers), so this runs just before the player can
-- reach the counter - the art is ready by the time they walk in.
local function preloadBoxes()
	if preloadedBoxes then
		return
	end
	preloadedBoxes = true
	task.spawn(function()
		local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
		local boxes = assets and assets:FindFirstChild("Boxes")
		if boxes then
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync({ boxes })
			end)
		end
	end)
end

function WarehouseController.Init(controllers: { [string]: any })
	others = controllers
end

function WarehouseController.Start()
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the Warehouse only exists on the client once it streams in, and it streams
		-- back out when the player leaves. So instead of one timed wait that gives up (and never connected the
		-- prompt if the district was slow to stream in), keep waiting for each (re)appearance and connect it.
		local function findPrompt(): ProximityPrompt?
			local env = workspace:WaitForChild("Environment", 10)
			local districts = env and env:WaitForChild("Districts", 10)
			local warehouse = districts and districts:WaitForChild("Warehouse", 10)
			local counter = warehouse and warehouse:WaitForChild("SupplyCounter", 10)
			local prompt = counter and counter:WaitForChild("SupplyPrompt", 10)
			return prompt and prompt:IsA("ProximityPrompt") and prompt or nil
		end
		local warned = false
		while true do
			local prompt = findPrompt()
			if prompt == nil then
				if not warned then
					warned = true
					warn("[WarehouseController] Warehouse.SupplyCounter not streamed in yet; retrying until it is")
				end
				task.wait(5)
				continue
			end
			prompt.Triggered:Connect(function()
				local shop = others.ShopController
				if shop and type(shop.OpenSupply) == "function" then
					shop.OpenSupply()
				end
			end)
			if DEBUG then
				print("[WarehouseController] ready: supply counter at the warehouse")
			end
			-- the prompt streams out with its district: wait for it to go away, then look for the next one
			prompt.Destroying:Wait()
		end
	end)
end

return WarehouseController
