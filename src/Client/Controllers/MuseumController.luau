-- MuseumController.luau
-- Purpose: the Museum of Restored Things on Workshop Lane: its Collection pedestal opens Sean's Collection Book.
-- Owner: Dev 1 (Ace) with Dev 3's CollectionController. Depends on: CollectionController.Open (Sean), the pedestal prompt at
-- Workspace.Environment.Districts.Museum.CollectionPedestal (Ace's Studio art: PromptAnchor.CollectionPrompt).
-- Client only. No remote, no data: the Collection Book already reads everything from ClientState, so nothing can be exploited here.

local MuseumController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local others: { [string]: any } = {}

function MuseumController.Init(controllers: { [string]: any })
	others = controllers
end

function MuseumController.Start()
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the Museum only exists on the client once it streams in, and it streams
		-- back out when the player leaves. So instead of one timed wait that gives up (and never connected the
		-- prompt if the district was slow to stream in), keep waiting for each (re)appearance and connect it.
		local function findPrompt(): ProximityPrompt?
			local env = workspace:WaitForChild("Environment", 10)
			local districts = env and env:WaitForChild("Districts", 10)
			local museum = districts and districts:WaitForChild("Museum", 10)
			local pedestal = museum and museum:WaitForChild("CollectionPedestal", 10)
			local anchor = pedestal and pedestal:WaitForChild("PromptAnchor", 10)
			local prompt = anchor and anchor:WaitForChild("CollectionPrompt", 10)
			return prompt and prompt:IsA("ProximityPrompt") and prompt or nil
		end
		local warned = false
		while true do
			local prompt = findPrompt()
			if prompt == nil then
				if not warned then
					warned = true
					warn("[MuseumController] Museum.CollectionPedestal not streamed in yet; retrying until it is")
				end
				task.wait(5)
				continue
			end
			prompt.Triggered:Connect(function()
				local collection = others.CollectionController
				if collection and type(collection.Open) == "function" then
					collection.Open()
				end
			end)
			if DEBUG then
				print("[MuseumController] ready: Collection pedestal at the museum")
			end
			-- the prompt streams out with its district: wait for it to go away, then look for the next one
			prompt.Destroying:Wait()
		end
	end)
end

return MuseumController
