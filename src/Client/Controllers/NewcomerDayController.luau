-- NewcomerDayController.luau (StarterPlayerScripts.Client.Controllers.NewcomerDayController)
-- Purpose: while I am a first-time player (server attribute DF_Newcomer) my game shows 8 AM and the closed shutters and
-- prompts are open for me. When the tutorial ends, a short timelapse runs forward to the server's real time.
-- Owner: Dev 1 (Ace). Depends on: Shared.Hours; HoursService (server) sets the attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Hours = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hours"))

local NewcomerDayController = {}

local MORNING = 8
local TIMELAPSE = 5 -- seconds
local LOCAL_PLAYER = Players.LocalPlayer

local others: { [string]: any } = {}
local day = false

local function serverHour(): number
	local override = workspace:GetAttribute("PHHourOverride")
	return if type(override) == "number" then override % 24 else Hours.hourAt(workspace:GetServerTimeNow())
end

-- this client only: the market's shutter and prompts, and my own shop's shutter
local function openDoors(open: boolean)
	local shutters = { workspace:FindFirstChild("MarketShutter") }
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == LOCAL_PLAYER.UserId then
			table.insert(shutters, plot:FindFirstChild("ShopShutter"))
		end
	end
	for _, shutter in shutters do
		if shutter:IsA("BasePart") then
			shutter.CanCollide = not open
			shutter.LocalTransparencyModifier = if open then 1 else 0
			local gui = shutter:FindFirstChildWhichIsA("SurfaceGui")
			if gui then
				gui.Enabled = not open
			end
		end
	end
	local marketOpen = workspace:GetAttribute("MarketOpen") ~= false
	for _, prompt in CollectionService:GetTagged("MarketPrompt") do
		if prompt:IsA("ProximityPrompt") then
			if open and not prompt.Enabled then
				prompt:SetAttribute("NewcomerOpened", prompt.ActionText)
				prompt.Enabled, prompt.ActionText = true, "Open"
			elseif not open and prompt:GetAttribute("NewcomerOpened") then
				prompt:SetAttribute("NewcomerOpened", nil)
				if not marketOpen then
					prompt.Enabled, prompt.ActionText = false, "Closed"
				end
			end
		end
	end
end

local function eveningFalls()
	local target = serverHour()
	if target < MORNING then
		target += 24
	end
	local start = os.clock()
	while os.clock() - start < TIMELAPSE do
		local k = (os.clock() - start) / TIMELAPSE
		workspace:SetAttribute("DF_ClientHour", (MORNING + (target - MORNING) * k * k * (3 - 2 * k)) % 24)
		task.wait()
	end
	workspace:SetAttribute("DF_ClientHour", nil)
	local hud = others.HudController
	if not Hours.shopOpen() and hud and hud.Notify then
		pcall(hud.Notify, "Info", "👵 Lola Idang: Ay, gabi na pala! Time flies when you're working.")
	end
end

function NewcomerDayController.Init(controllers)
	others = controllers
end

function NewcomerDayController.Start()
	task.spawn(function()
		while true do
			local newcomer = LOCAL_PLAYER:GetAttribute("DF_Newcomer") == true
			if newcomer then
				day = true
				workspace:SetAttribute("DF_ClientHour", MORNING)
				openDoors(true)
			elseif day then
				day = false
				openDoors(false)
				eveningFalls()
			end
			task.wait(0.5)
		end
	end)
end

return NewcomerDayController
