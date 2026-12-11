-- IntroStage.luau (StarterPlayerScripts.Client.IntroStage)
-- Purpose: the intro's "movie set", this client only: no HUD or buttons, an empty town (no people or vehicles) until the
-- lantern is placed, night while the town is dark and a sunrise after it. Each call returns an undo that is safe to repeat.
-- Owner: Dev 1 (Ace). Depends on: Shared.Hours.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local TextChatService = game:GetService("TextChatService")

local Hours = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hours"))

local IntroStage = {}

local NIGHT = 20.5
-- screens the intro itself needs; every other one stays off until it ends
local KEEP = { Intro = true, Restoration = true, TouchGui = true, Freecam = true }
local CORE = { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health }

function IntroStage.HideHud(): () -> ()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { [Instance]: boolean } = {}
	local core = {}
	for _, kind in CORE do
		core[kind] = StarterGui:GetCoreGuiEnabled(kind)
		StarterGui:SetCoreGuiEnabled(kind, false)
	end
	local function off(item: any)
		if item.Enabled then
			hidden[item] = true
			item.Enabled = false
		end
	end
	-- checked every frame: controllers switch their screens back on by themselves
	local connection = RunService.RenderStepped:Connect(function()
		for _, screen in gui:GetChildren() do
			if (screen:IsA("ScreenGui") or screen:IsA("BillboardGui")) and not KEEP[screen.Name] then
				off(screen)
			end
		end
		local character = Players.LocalPlayer.Character
		local head = character and character:FindFirstChild("Head")
		for _, d in if head then head:GetChildren() else {} do -- my own name / title tag
			if d:IsA("BillboardGui") then
				off(d)
			end
		end
		for _, d in if character then character:GetDescendants() else {} do -- and my title auras
			if d:IsA("Highlight") or d:IsA("ParticleEmitter") then
				off(d)
			end
		end
	end)
	local bubbles = TextChatService:FindFirstChildOfClass("BubbleChatConfiguration")
	local bubblesWere = bubbles ~= nil and bubbles.Enabled
	if bubbles then
		bubbles.Enabled = false -- townsfolk chatter floats over people who are hidden
	end
	local done = false
	return function()
		if done then
			return
		end
		done = true
		connection:Disconnect()
		if bubbles then
			bubbles.Enabled = bubblesWere
		end
		for item in hidden do
			if item.Parent then
				(item :: any).Enabled = true
			end
		end
		for kind, was in core do
			StarterGui:SetCoreGuiEnabled(kind, was)
		end
	end
end

-- Hides every person and vehicle. Returns `release(seconds)`: they fade back in over that long.
-- A model with the attribute IntroKeep (Lola) and my own character are left alone.
function IntroStage.EmptyTown(): (number?) -> ()
	local models: { [Model]: boolean } = {}
	local switched: { [Instance]: boolean } = {}
	local done = false

	local function vehicle(d: Instance): boolean
		local parent = d.Parent
		return d:IsA("Model") and parent ~= nil and (parent.Name == "Jeepneys" or parent.Name == "Tricycles" or d.Name == "DepotTricycle")
	end
	local function consider(d: Instance)
		local model: Instance? = nil
		if d:IsA("Humanoid") or d:IsA("AnimationController") then
			model = d.Parent
		elseif vehicle(d) then
			model = d
		end
		if model and model:IsA("Model") and model ~= Players.LocalPlayer.Character and not model:GetAttribute("IntroKeep")
			and not model.Name:match("^Intro") and model:FindFirstAncestorWhichIsA("ViewportFrame") == nil then
			models[model] = true
		end
	end
	for _, d in workspace:GetDescendants() do
		consider(d)
	end
	local added = workspace.DescendantAdded:Connect(function(d)
		task.defer(consider, d)
	end)

	local function sweep()
		for model in models do
			if model.Parent == nil then
				models[model] = nil
				continue
			end
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 1
				elseif d:IsA("BillboardGui") then
					-- their controllers keep re-enabling name tags and bubbles; they never touch this property
					if d.PlayerToHideFrom == nil then
						switched[d] = true
						d.PlayerToHideFrom = Players.LocalPlayer
					end
				elseif (d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Highlight")
					or d:IsA("ProximityPrompt") or d:IsA("Beam") or d:IsA("Trail")) and (d :: any).Enabled then
					switched[d] = true
					(d :: any).Enabled = false
				elseif d:IsA("Sound") and d.Volume > 0 then
					d:SetAttribute("IntroVolume", d.Volume)
					d.Volume = 0
					switched[d] = true
				end
			end
		end
	end
	local clock = 1
	local ticking = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock >= 0.2 then
			clock = 0
			sweep()
		end
	end)

	return function(seconds: number?)
		if done then
			return
		end
		done = true
		added:Disconnect()
		ticking:Disconnect()
		local fading = {}
		for model in models do
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					table.insert(fading, d)
				end
			end
		end
		for d in switched do
			if d:IsA("Sound") then
				d.Volume = d:GetAttribute("IntroVolume") or d.Volume
			elseif d:IsA("BillboardGui") then
				d.PlayerToHideFrom = nil
			else
				(d :: any).Enabled = true
			end
		end
		local length = seconds or 0
		local value = Instance.new("NumberValue")
		value.Value = 1
		value.Changed:Connect(function(alpha)
			for _, d in fading do
				(d :: any).LocalTransparencyModifier = alpha
			end
		end)
		if length > 0 then
			local fade = TweenService:Create(value, TweenInfo.new(length), { Value = 0 })
			fade.Completed:Connect(function()
				value:Destroy()
			end)
			fade:Play()
		else
			value.Value = 0
			value:Destroy()
		end
	end
end

-- Holds my sky at night. Returns `sunrise(seconds)`: the clock runs forward to the real game time, then lets go.
function IntroStage.NightFall(): (number?) -> ()
	Lighting:SetAttribute("PreviewClock", NIGHT)
	local done = false
	return function(seconds: number?)
		if done then
			return
		end
		done = true
		local length = seconds or 0
		if length > 0 then
			local start = os.clock()
			while os.clock() - start < length do
				local k = (os.clock() - start) / length
				local target = Hours.now()
				if target < NIGHT then
					target += 24
				end
				Lighting:SetAttribute("PreviewClock", (NIGHT + (target - NIGHT) * k * k * (3 - 2 * k)) % 24)
				task.wait()
			end
		end
		Lighting:SetAttribute("PreviewClock", nil)
	end
end

return IntroStage
