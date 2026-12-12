-- StaffStop.luau (StarterPlayerScripts.Client.StaffStop)
-- Purpose: the staff for sale (docs/17): 2 or 3 people at one jeepney stop: two on the bench, the third on a suitcase. Walk up to one: a card at
-- the bottom of the screen shows their role, rarity, price and what they do; hold E (or its button) to hire them (RequestBuyStaff(slot)). Someone you hired gets up and
-- is gone for you; other players still see them. Who sits where comes from Workspace.StaffStockId (StaffService) and
-- Shared.StaffRules.stock: the server checks the same list, the distance, the level and the cash again.
-- Owner: Dev 3 (Sean). Depends on: StaffLook, NpcKit, StaffRules, Config.Staff, ClientState, Remotes. Started by StaffController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local StaffRules = require(Shared:WaitForChild("StaffRules"))
local Staff = require(Shared.Config:WaitForChild("Staff"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))
local NpcKit = require(script.Parent:WaitForChild("NpcKit"))
local StaffLook = require(script.Parent:WaitForChild("StaffLook"))
local WindowKit = require(script.Parent:WaitForChild("WindowKit"))

local StaffStop = {}

local DEBUG = game:GetService("RunService"):IsStudio()
local TICK = 0.5
local SHOW_WITHIN = 170 -- studs from the camera
local SCALE = 0.85 -- a little smaller, so two fit on the bench (5 studs wide) without touching
local SPACING = 2.7 -- studs between the two on the bench
-- the third one sits on a suitcase beside the shelter: { along the bench, towards the road }, the first one with free ground
local CASE_SPOTS = { { -4.9, 0 }, { 4.9, 0 }, { -4.7, 2 }, { 4.7, 2 }, { -4.2, 3.5 }, { 4.2, 3.5 }, { 0, 4 } }
local SIT_HEIGHT = 1.35 -- body centre above the seat
local LINES = { "Boss, hiring po ba kayo?", "Masipag po ako, promise!", "Naghihintay ng jeep... o ng trabaho 😄", "Kunin niyo na ako, boss!", "Marunong po ako niyan" }

local make = HudKit.make
local C = Skin.COLORS
local folder: Folder
local shownKey = "" -- stock id + who is still there, to rebuild only when it changes
local people: { any } = {}
local rng = Random.new()

local function log(...)
	if DEBUG then
		print("[StaffStop]", ...)
	end
end

local function stockId(): number?
	local id = workspace:GetAttribute("StaffStockId")
	return if type(id) == "number" and id ~= 0 then id else nil
end

local function bought(id: number, slot: number): boolean
	local mine = ClientState.Get("staff.stock")
	return type(mine) == "table" and mine.id == id and type(mine.bought) == "table" and mine.bought[tostring(slot)] == true
end

-- The stop that has staff I can still hire, or nil (the Staff window tells the player where to go), and how many.
function StaffStop.Where(): (string?, number)
	local id = stockId()
	if id == nil then
		return nil, 0
	end
	local stock = StaffRules.stock(id)
	local left = 0
	for _, c in stock.list do
		if not bought(id, c.slot) then
			left += 1
		end
	end
	return if left > 0 then stock.stop else nil, left
end

local function benchOf(stop: string): BasePart?
	local town = workspace:FindFirstChild("TownT2")
	local transit = town and town:FindFirstChild("Transit")
	local stops = transit and transit:FindFirstChild("JeepStops")
	local shed = stops and stops:FindFirstChild("Shed_" .. stop)
	local seat = shed and shed:FindFirstChild("BenchSeat")
	return if seat and seat:IsA("BasePart") then seat else nil
end

local hideCard: (any) -> ()

local function clear()
	hideCard(nil)
	for _, p in people do
		p.body.model:Destroy()
		p.spot:Destroy()
		if p.case then
			p.case:Destroy()
		end
	end
	table.clear(people)
end

-- ===== the hire card: one card at the bottom of the screen for the person I stand next to. It replaces Roblox's own prompt
-- button (ProximityPromptStyle.Custom), so the key hint, the hold bar and the info can never cover each other. =====

local CARD = Vector2.new(520, 118)
local cardGui: ScreenGui
local card: Frame? = nil
local cardPrompt: ProximityPrompt? = nil

function hideCard(prompt: ProximityPrompt?)
	if card and (prompt == nil or prompt == cardPrompt) then
		card:Destroy()
		card, cardPrompt = nil, nil
	end
end

local function keyHint(): string
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return "Hold the button"
	elseif input == Enum.PreferredInput.Gamepad then
		return "Hold X"
	end
	return "Hold E"
end

local function showCard(prompt: ProximityPrompt, c: any)
	hideCard(nil)
	local color = StaffLook.COLOR[c.rarity]
	local f = make("Frame", {
		Name = "HireCard", AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = C.walnut, BorderSizePixel = 0, Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
	}, cardGui)
	card, cardPrompt = f, prompt
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, f)
	make("UIStroke", { Color = color, Thickness = 3 }, f)
	local scale = make("UIScale", { Scale = 1 }, f)
	local screen = cardGui.AbsoluteSize
	local fit = math.clamp(math.min(screen.Y / 420, (screen.X - 24) / CARD.X), 0.6, 1.25)
	scale.Scale = fit
	if not HudKit.Reduced() then
		scale.Scale = fit * 0.85
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	end
	StaffLook.Portrait(f, c.role, c.rarity, 94, UDim2.fromOffset(12, 12))
	make("TextLabel", {
		Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(118, 10), Size = UDim2.fromOffset(250, 26), FontFace = Skin.FONT_TITLE,
		Text = string.upper(c.role), TextColor3 = C.text, TextSize = 23, TextXAlignment = Enum.TextXAlignment.Left,
	}, f)
	make("TextLabel", {
		Name = "Rarity", BackgroundTransparency = 1, Position = UDim2.fromOffset(118, 35), Size = UDim2.fromOffset(250, 18), FontFace = Skin.FONT_TITLE,
		Text = `{string.upper(c.rarity)} · {Staff.ShiftsPerHire} SHIFTS`, TextColor3 = color, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	}, f)
	StaffLook.Chips(f, c.role, c.rarity, UDim2.fromOffset(118, 59), UDim2.fromOffset(250, 52))

	local open = StaffRules.unlocked(c.rarity, tonumber(ClientState.Get("level")) or 1)
	local button = make("TextButton", {
		Name = "Hire", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 18), Size = UDim2.fromOffset(128, 54), FontFace = Skin.FONT_TITLE, Text = "",
		TextSize = 20, AutoButtonColor = false,
	}, f)
	local hint = make("TextLabel", {
		Name = "Hint", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -14, 0, 80), Size = UDim2.fromOffset(128, 22),
		FontFace = Skin.FONT_TEXT, Text = "", TextColor3 = C.textDim, TextSize = 15,
	}, f)
	local function update()
		local poor = (tonumber(ClientState.Get("cash")) or 0) < c.price
		WindowKit.Chunky(button, if open and not poor then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Disabled, 22)
		button.Text = if open then `Hire ${c.price}` else `🔒 Level {Staff.UnlockLevel[c.rarity]}`
		hint.Text = if not open then "Level up to hire" elseif poor then "Not enough cash" else keyHint()
	end
	update()
	local cash = ClientState.OnChanged("cash", update)
	local input = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update)

	-- the hold bar fills the button itself
	local face = button:WaitForChild("DfFace")
	local fill = make("Frame", { Name = "Hold", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, face)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, fill)
	local tween: Tween? = nil
	local function hold(on: boolean)
		if tween then
			tween:Cancel()
		end
		tween = TweenService:Create(fill, TweenInfo.new(if on then prompt.HoldDuration else 0.12, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(if on then 1 else 0, 1) })
		tween:Play()
	end
	local began = prompt.PromptButtonHoldBegan:Connect(function()
		hold(true)
	end)
	local ended = prompt.PromptButtonHoldEnded:Connect(function()
		hold(false)
	end)
	-- mouse and touch hold the same prompt
	local function press(i: InputObject): boolean
		return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
	end
	button.InputBegan:Connect(function(i)
		if press(i) then
			prompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(i)
		if press(i) then
			prompt:InputHoldEnd()
		end
	end)
	f.Destroying:Connect(function()
		began:Disconnect()
		ended:Disconnect()
		input:Disconnect()
		cash.Disconnect()
	end)
end

-- A travel suitcase on the ground beside the shelter; returns it and the middle of its top, or nil if there is no free ground.
local function suitcase(bench: BasePart, color: Color3): (Model?, Vector3?)
	local look, along = bench.CFrame.LookVector, bench.CFrame.RightVector
	for _, try in CASE_SPOTS do
		local spot = bench.Position + along * try[1] + look * try[2]
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { folder }
		local hit = workspace:Raycast(spot + Vector3.new(0, 1.5, 0), Vector3.new(0, -6, 0), params)
		local free = hit ~= nil and hit.Position.Y < bench.Position.Y - 0.8
		if hit and free then
			-- a ray that starts inside a wall does not see it, so look for anything solid where the body goes
			local box = CFrame.lookAlong(Vector3.new(spot.X, hit.Position.Y + 2.6, spot.Z) + look * 0.4, look)
			for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(2.8, 4.2, 2.6)) do
				local model = part:FindFirstAncestorOfClass("Model")
				if part.CanCollide and part.Transparency < 1 and not (model and model:FindFirstChildOfClass("Humanoid")) then
					free = false
					break
				end
			end
		end
		if hit and free then
			local tall = bench.Position.Y + bench.Size.Y / 2 - hit.Position.Y -- as high as the bench, so both sit the same way
			local at = CFrame.lookAlong(hit.Position + Vector3.new(0, tall / 2, 0), look)
			local model = make("Model", { Name = "Suitcase" }, folder)
			local function part(size: Vector3, offset: CFrame, c: Color3)
				make("Part", {
					Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Size = size, CFrame = at * offset, Color = c,
					Material = Enum.Material.SmoothPlastic,
				}, model)
			end
			part(Vector3.new(2.2, tall, 1.2), CFrame.new(), color)
			for _, x in { -0.7, 0.7 } do
				part(Vector3.new(0.2, tall + 0.04, 1.26), CFrame.new(x, 0, 0), Color3.fromRGB(70, 50, 36))
			end
			part(Vector3.new(0.6, 0.14, 0.2), CFrame.new(0, tall * 0.2, -0.68), Color3.fromRGB(236, 206, 130))
			return model, hit.Position + Vector3.new(0, tall, 0)
		end
	end
	return nil, nil
end

local function seat(c: any, index: number, bench: BasePart): any
	local body = StaffLook.Make(c.role, c.rarity, c.rarity)
	if body == nil then
		return nil
	end
	local look = bench.CFrame.LookVector
	local along = bench.CFrame.RightVector
	local at = bench.Position + Vector3.new(0, bench.Size.Y / 2, 0) + along * ((index - 1.5) * SPACING)
	local case = nil
	if index > 2 then
		local top
		case, top = suitcase(bench, StaffLook.COLOR[c.rarity]:Lerp(Color3.fromRGB(90, 60, 40), 0.45))
		at = top or (bench.Position + look * 2.2 + Vector3.new(0, bench.Size.Y / 2, 0))
	end
	body.model:ScaleTo(body.model:GetScale() * SCALE)
	body.model:PivotTo(CFrame.lookAlong(at + Vector3.new(0, SIT_HEIGHT * SCALE, 0) - look * 0.1, look))
	body.model.Parent = folder
	NpcKit.Play(body, "sit")
	NpcKit.SetTag(body, true)
	local tag = body.tag and body.tag:FindFirstChild("Text")
	if tag and tag:IsA("TextLabel") then
		tag.TextColor3 = StaffLook.COLOR[c.rarity]
		tag.Text = string.upper(c.rarity)
	end
	local spot = make("Part", {
		Name = "StaffSpot" .. c.slot, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.5,
		CFrame = CFrame.new(at + Vector3.new(0, 1.5, 0) + look * 1),
	}, folder)
	local prompt = make("ProximityPrompt", {
		Name = "Hire", Style = Enum.ProximityPromptStyle.Custom, ObjectText = `{c.rarity} {c.role}`, ActionText = `Hire for ${c.price}`, HoldDuration = 0.6,
		MaxActivationDistance = 9, RequiresLineOfSight = false, KeyboardKeyCode = Enum.KeyCode.E, GamepadKeyCode = Enum.KeyCode.ButtonX,
	}, spot)
	local glow: Highlight? = nil -- an outline shows who the card is about
	prompt.PromptShown:Connect(function()
		showCard(prompt, c)
		glow = make("Highlight", { Name = "Chosen", FillTransparency = 1, OutlineColor = StaffLook.COLOR[c.rarity], DepthMode = Enum.HighlightDepthMode.Occluded, Adornee = body.model }, body.model)
	end)
	prompt.PromptHidden:Connect(function()
		hideCard(prompt)
		if glow then
			glow:Destroy()
			glow = nil
		end
	end)
	prompt.Triggered:Connect(function()
		Remotes.RequestBuyStaff:FireServer(c.slot)
	end)
	return { body = body, spot = spot, case = case, nextLine = os.clock() + rng:NextNumber(3, 12), bubbleUntil = 0 }
end

local function refresh()
	local id = stockId()
	local stock = id and StaffRules.stock(id)
	local bench = stock and benchOf(stock.stop) -- nil while that part of town is not streamed in
	local camera = workspace.CurrentCamera
	local near = bench ~= nil and camera ~= nil and (bench.Position - camera.CFrame.Position).Magnitude < SHOW_WITHIN
	local key = ""
	if id and stock and near then
		key = tostring(id) .. ":" .. tostring(ClientState.Get("level"))
		for _, c in stock.list do
			if bought(id, c.slot) then
				key ..= "-" .. c.slot
			end
		end
	end
	if key == shownKey then
		return
	end
	shownKey = key
	clear()
	if key == "" then
		return
	end
	local list = (stock :: any).list
	for i, c in list do
		if not bought(id :: number, c.slot) then
			local person = seat(c, i, bench :: BasePart)
			if person then
				table.insert(people, person)
			end
		end
	end
	log(#people, "people at", (stock :: any).stop)
end

function StaffStop.Start()
	if not NpcKit.LoadLooks() then
		return
	end
	cardGui = make("ScreenGui", { Name = "StaffHire", ResetOnSpawn = false, DisplayOrder = 4 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	folder = Instance.new("Folder")
	folder.Name = "StaffStop"
	folder.Parent = workspace
	while true do
		local ok, err = pcall(refresh)
		if not ok then
			warn("[StaffStop]", err)
		end
		local now = os.clock()
		for _, p in people do
			if p.bubbleUntil > 0 and now > p.bubbleUntil then
				p.bubbleUntil = 0
				NpcKit.SetBubble(p.body, nil)
			elseif now > p.nextLine then
				p.nextLine = now + rng:NextNumber(14, 26)
				p.bubbleUntil = now + 4
				NpcKit.SetBubble(p.body, LINES[rng:NextInteger(1, #LINES)])
			end
		end
		task.wait(TICK)
	end
end

return StaffStop
