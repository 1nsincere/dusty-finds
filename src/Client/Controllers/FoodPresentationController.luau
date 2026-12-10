-- Owner: Dwayne. Mouse/touch input and cosmetic feedback for the approved Fishball Tool.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FoodPresentationController = {}
function FoodPresentationController.Init() end

function FoodPresentationController.Start()
	local player = Players.LocalPlayer
	local remotes = require(ReplicatedStorage.Shared.Remotes)
	local state = require(script.Parent.Parent.ClientState)
	local assets = ReplicatedStorage:WaitForChild("Assets")
	local gui = Instance.new("ScreenGui")
	gui.Name = "FoodPresentation"
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local eat = Instance.new("TextButton")
	eat.Name = "Eat"
	eat.AnchorPoint = Vector2.new(.5, 1)
	eat.Position = UDim2.new(.5, 0, 1, -62)
	eat.Size = UDim2.fromOffset(96, 44)
	eat.BackgroundColor3 = Color3.fromRGB(38, 115, 104)
	eat.TextColor3 = Color3.new(1, 1, 1)
	eat.Font = Enum.Font.GothamBold
	eat.TextSize = 16
	eat.Text = "Eat"
	eat.Visible = false
	eat.Parent = gui

	local equipped, pending, track, sound
	local connection
	local characterConnection
	local removedConnection
	local useId = 0

	local function stopEffects()
		if track then track:Stop(.08); track:Destroy(); track = nil end
		if sound then sound:Destroy(); sound = nil end
	end

	local function clear()
		if connection then connection:Disconnect(); connection = nil end
		equipped, pending = nil, nil
		eat.Visible = false
		eat.Active = true
		eat.Text = "Eat"
		stopEffects()
	end

	local function request()
		local char = player.Character
		if pending or not equipped or equipped.Parent ~= char or not equipped.Enabled then return end
		local token = equipped:GetAttribute("FoodToken")
		if type(token) ~= "string" then return end
		pending = token
		useId += 1
		local generation = useId
		eat.Active = false
		eat.Text = "Eating…"
		remotes.RequestEatFood:FireServer(token, generation)
		task.delay(4, function()
			if pending ~= token or useId ~= generation then return end
			pending = nil
			stopEffects()
			eat.Active = true
			eat.Text = "Eat"
		end)
	end

	local function watchCharacter(char)
		clear()
		if characterConnection then characterConnection:Disconnect() end
		if removedConnection then removedConnection:Disconnect() end
		local function watch(child)
			if not child:IsA("Tool") or child.Name ~= "FishballSkewer" or type(child:GetAttribute("FoodToken")) ~= "string" then return end
			clear()
			equipped = child
			eat.Visible = UserInputService.TouchEnabled
			connection = child.Activated:Connect(request)
		end
		characterConnection = char.ChildAdded:Connect(watch)
		removedConnection = char.ChildRemoved:Connect(function(child)
			if child == equipped then clear() end
		end)
		for _, child in char:GetChildren() do watch(child) end
	end

	eat.Activated:Connect(request)
	player.CharacterAdded:Connect(watchCharacter)
	player.CharacterRemoving:Connect(clear)
	if player.Character then watchCharacter(player.Character) end

	remotes.FoodVendorResult.OnClientEvent:Connect(function(message)
		if message.id ~= pending or message.useId ~= useId or not pending
			or not equipped or equipped.Parent ~= player.Character then return end
		if message.kind == "eat" and message.ok then
			local folder = assets:FindFirstChild("FoodPresentation")
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			local clip = folder and humanoid and folder:FindFirstChild("FishballBite" .. humanoid.RigType.Name)
			if clip and clip:IsA("Animation") and clip.AnimationId ~= "" and animator then
				local ok, loaded = pcall(animator.LoadAnimation, animator, clip)
				if ok then
					track = loaded
					track.Priority = Enum.AnimationPriority.Action
					track.Looped = false
					track:Play(if state.Get("settings.reduceEffects") == true then 0 else .08)
				end
			end
			local cue = folder and folder:FindFirstChild("FishballBiteSound")
			if state.Get("settings.sfx") ~= false and cue and cue:IsA("Sound") and cue.SoundId ~= "" then
				sound = cue:Clone()
				sound.Parent = gui
				sound:Play()
			end
		elseif message.kind == "cancelled" or (message.kind == "eat" and not message.ok) then
			pending = nil
			eat.Active = true
			eat.Text = "Eat"
			stopEffects()
		elseif message.kind == "eaten" then
			clear()
		end
	end)
end

return FoodPresentationController
