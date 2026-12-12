-- StaffStop.luau (StarterPlayerScripts.Client.StaffStop)
-- Purpose: the staff for sale (docs/17): 2 or 3 people at one jeepney stop, two on the bench and the third on a suitcase, under a "HIRING"
-- sign. Walk up to the stop: ONE card at the bottom of the screen shows everybody there. Choose who you want (tap their
-- portrait, click the person, keys 1-3, D-pad) and hold E or the Hire button to hire them (RequestBuyStaff(slot)).
-- Someone you hired is gone for you; other players still see them. Who sits where comes from Workspace.StaffStockId (StaffService)
-- and Shared.StaffRules.stock: the server checks the same list, the distance, the level and the cash again.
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

-- ===== the hire card =====
-- One card for the whole stop. It replaces Roblox's own prompt button (ProximityPromptStyle.Custom), and there is one prompt per stop:
-- the player chooses the person on the card, not by standing closest to them.

local THUMB = 84 -- pixels per portrait in the row
local cardGui: ScreenGui
local card: { frame: Frame, choose: (number) -> (), chosen: number, close: () -> () }? = nil
local prompt: ProximityPrompt? = nil
local promptPart: BasePart? = nil
local sign: BillboardGui? = nil
local glow: Highlight? = nil -- the outline on the chosen person
local holding = false

local function hideCard()
	if card then
		card.close()
		card = nil
	end
	if glow then
		glow:Destroy()
		glow = nil
	end
	holding = false
end

local function clear()
	hideCard()
	for _, p in people do
		p.body.model:Destroy()
		p.spot:Destroy()
		if p.case then
			p.case:Destroy()
		end
	end
	table.clear(people)
	if promptPart then
		promptPart:Destroy()
		promptPart, prompt = nil, nil
	end
	if sign then
		sign:Destroy()
		sign = nil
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

local function showCard()
	hideCard()
	local thePrompt = prompt
	if thePrompt == nil or #people == 0 then
		return
	end
	local count = #people
	local infoX = 12 + count * THUMB + 8
	local width = infoX + 250 + 150
	local f = make("Frame", {
		Name = "HireCard", AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = C.walnut, BorderSizePixel = 0, Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.fromOffset(width, 120),
	}, cardGui)
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, f)
	local edge = make("UIStroke", { Color = C.cream, Thickness = 3 }, f)
	local scale = make("UIScale", { Scale = 1 }, f)
	local screen = cardGui.AbsoluteSize
	local fit = math.clamp(math.min(screen.Y / 420, (screen.X - 24) / width), 0.55, 1.25)
	scale.Scale = fit
	if not HudKit.Reduced() then
		scale.Scale = fit * 0.85
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	end

	-- the Hire button; the hold bar fills the button itself
	local button = make("TextButton", {
		Name = "Hire", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 18), Size = UDim2.fromOffset(128, 54), FontFace = Skin.FONT_TITLE, Text = "",
		TextSize = 20, AutoButtonColor = false,
	}, f)
	local hint = make("TextLabel", {
		Name = "Hint", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -14, 0, 80), Size = UDim2.fromOffset(128, 22),
		FontFace = Skin.FONT_TEXT, Text = "", TextColor3 = C.textDim, TextSize = 15,
	}, f)
	WindowKit.Chunky(button, WindowKit.BUTTON.Gold, 22)
	local fill = make("Frame", { Name = "Hold", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, button:WaitForChild("DfFace"))
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, fill)

	local thumbs: { any } = {}
	local info: Frame? = nil
	local chosen = 1

	local function update()
		local c = people[chosen].candidate
		local open = StaffRules.unlocked(c.rarity, tonumber(ClientState.Get("level")) or 1)
		local poor = (tonumber(ClientState.Get("cash")) or 0) < c.price
		WindowKit.Chunky(button, if open and not poor then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Disabled, 22)
		button.Text = if open then `Hire ${c.price}` else `🔒 Level {Staff.UnlockLevel[c.rarity]}`
		hint.Text = if not open then "Level up to hire" elseif poor then "Not enough cash" else keyHint()
		for _, thumb in thumbs do
			thumb.key.Visible = count > 1 and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		end
	end

	local function choose(index: number)
		if holding or people[index] == nil then
			return -- never swap the person while the hold bar is running
		end
		chosen = index
		if card then
			card.chosen = index
		end
		local person = people[index]
		local c = person.candidate
		local color = StaffLook.COLOR[c.rarity]
		edge.Color = color
		for i, thumb in thumbs do
			thumb.shade.Visible = i ~= index
			thumb.edge.Color = if i == index then C.cream else StaffLook.COLOR[people[i].candidate.rarity]
			thumb.edge.Thickness = if i == index then 4 else 2
		end
		if info then
			info:Destroy()
		end
		local panel = make("Frame", { Name = "Info", BackgroundTransparency = 1, Position = UDim2.fromOffset(infoX, 0), Size = UDim2.fromOffset(250, 120) }, f)
		info = panel
		make("TextLabel", {
			Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 10), Size = UDim2.fromOffset(250, 26), FontFace = Skin.FONT_TITLE,
			Text = string.upper(c.role), TextColor3 = C.text, TextSize = 23, TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
		make("TextLabel", {
			Name = "Rarity", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 35), Size = UDim2.fromOffset(250, 18), FontFace = Skin.FONT_TITLE,
			Text = `{string.upper(c.rarity)} · {Staff.ShiftsPerHire} SHIFTS`, TextColor3 = color, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
		}, panel)
		StaffLook.Chips(panel, c.role, c.rarity, UDim2.fromOffset(0, 59), UDim2.fromOffset(250, 52))
		if glow then
			glow:Destroy()
		end
		glow = make("Highlight", {
			Name = "Chosen", FillTransparency = 1, OutlineColor = color, DepthMode = Enum.HighlightDepthMode.Occluded, Adornee = person.body.model,
		}, person.body.model)
		update()
	end

	for i, person in people do
		local c = person.candidate
		local portrait = StaffLook.Portrait(f, c.role, c.rarity, THUMB - 10, UDim2.fromOffset(12 + (i - 1) * THUMB, 12))
		local shade = make("Frame", { Name = "Shade", BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 3 }, portrait)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, shade)
		local key = make("TextLabel", {
			Name = "Key", AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = C.cream, BorderSizePixel = 0, Position = UDim2.new(0.5, 0, 1, 5), Size = UDim2.fromOffset(22, 18),
			FontFace = Skin.FONT_TITLE, Text = tostring(i), TextColor3 = C.ink, TextSize = 15,
		}, portrait)
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, key)
		local pick = make("TextButton", { Name = "Pick", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 26), Text = "", ZIndex = 5 }, portrait)
		pick.Activated:Connect(function()
			choose(i)
		end)
		thumbs[i] = { shade = shade, key = key, edge = portrait:FindFirstChildOfClass("UIStroke") }
	end

	local tween: Tween? = nil
	local function hold(on: boolean)
		holding = on
		if tween then
			tween:Cancel()
		end
		tween = TweenService:Create(fill, TweenInfo.new(if on then thePrompt.HoldDuration else 0.12, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(if on then 1 else 0, 1) })
		tween:Play()
	end
	-- mouse and touch hold the same prompt as the E key
	local function press(i: InputObject): boolean
		return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
	end
	button.InputBegan:Connect(function(i)
		if press(i) then
			thePrompt:InputHoldBegin()
		end
	end)
	button.InputEnded:Connect(function(i)
		if press(i) then
			thePrompt:InputHoldEnd()
		end
	end)
	local links = {
		thePrompt.PromptButtonHoldBegan:Connect(function()
			hold(true)
		end),
		thePrompt.PromptButtonHoldEnded:Connect(function()
			hold(false)
		end),
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update),
		UserInputService.InputBegan:Connect(function(i, typing)
			if typing then
				return
			end
			if i.KeyCode == Enum.KeyCode.One then
				choose(1)
			elseif i.KeyCode == Enum.KeyCode.Two then
				choose(2)
			elseif i.KeyCode == Enum.KeyCode.Three then
				choose(3)
			elseif i.KeyCode == Enum.KeyCode.DPadLeft then
				choose(chosen - 1)
			elseif i.KeyCode == Enum.KeyCode.DPadRight then
				choose(chosen + 1)
			end
		end),
	}
	local cash = ClientState.OnChanged("cash", update)
	card = {
		frame = f, choose = choose, chosen = 1,
		close = function()
			for _, link in links do
				link:Disconnect()
			end
			cash.Disconnect()
			f:Destroy()
		end,
	}
	choose(1)
end

local seen: (() -> ())? = nil
-- Called when the player walks up to the stop (the red dot on the Staff button can go).
function StaffStop.OnSeen(callback: () -> ())
	seen = callback
end

-- The one prompt of the stop (in the middle of the people) and the sign over the roof.
local function buildStop(bench: BasePart)
	local look = bench.CFrame.LookVector
	local middle = Vector3.zero
	for _, p in people do
		middle += p.spot.Position / #people
	end
	local part = make("Part", {
		Name = "HirePoint", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one * 0.5,
		CFrame = CFrame.new(middle + look * 1.2),
	}, folder)
	promptPart = part
	local new = make("ProximityPrompt", {
		Name = "Hire", Style = Enum.ProximityPromptStyle.Custom, ObjectText = "Staff for hire", ActionText = "Hire", HoldDuration = 0.6,
		MaxActivationDistance = 11, RequiresLineOfSight = false, KeyboardKeyCode = Enum.KeyCode.E, GamepadKeyCode = Enum.KeyCode.ButtonX,
	}, part)
	prompt = new
	new.PromptShown:Connect(function()
		showCard()
		if seen then
			seen()
		end
	end)
	new.PromptHidden:Connect(hideCard)
	new.Triggered:Connect(function()
		local person = card and people[card.chosen]
		if person then
			Remotes.RequestBuyStaff:FireServer(person.candidate.slot)
		end
	end)

	-- sized in studs, so it stays part of the world: small from far away, never over the HUD
	local board = make("BillboardGui", {
		Name = "HiringSign", Adornee = bench, Size = UDim2.fromScale(6.4, 1.7), StudsOffsetWorldSpace = Vector3.new(0, 7.6, 0), LightInfluence = 0, MaxDistance = SHOW_WITHIN,
	}, part)
	sign = board
	local plate = make("Frame", { Name = "Plate", BackgroundColor3 = C.gold, BorderSizePixel = 0, Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.94, 0.84) }, board)
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, plate)
	make("TextLabel", {
		Name = "Text", BackgroundTransparency = 1, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.76), FontFace = Skin.FONT_TITLE, Text = "🧳 STAFF FOR HIRE",
		TextColor3 = C.ink, TextScaled = true,
	}, plate)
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
	-- an invisible box around them: clicking or tapping the person chooses them on the card
	local spot = make("Part", {
		Name = "StaffSpot" .. c.slot, Anchored = true, CanCollide = false, CanTouch = false, Transparency = 1, Size = Vector3.new(2.5, 4.2, 2.6),
		CFrame = CFrame.lookAlong(at + Vector3.new(0, 1.2, 0) + look * 0.5, look),
	}, folder)
	local click = make("ClickDetector", { MaxActivationDistance = 24 }, spot)
	local person: any = { body = body, spot = spot, case = case, candidate = c, nextLine = os.clock() + rng:NextNumber(3, 12), bubbleUntil = 0 }
	click.MouseClick:Connect(function()
		local index = table.find(people, person)
		if card and index then
			card.choose(index)
		end
	end)
	return person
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
	if #people > 0 then
		-- number them from left to right as the player sees them, the same order as the portraits on the card
		local left = (bench :: BasePart).CFrame.RightVector
		table.sort(people, function(a, b)
			return a.spot.Position:Dot(left) > b.spot.Position:Dot(left)
		end)
		for i, p in people do
			local rarity = p.candidate.rarity
			local tag = p.body.tag and p.body.tag:FindFirstChild("Text")
			if tag and tag:IsA("TextLabel") then
				tag.TextColor3 = StaffLook.COLOR[rarity]
				tag.Text = if #people > 1 then `{i} · {StaffLook.ICON[p.candidate.role]}` else StaffLook.ICON[p.candidate.role]
			end
		end
		buildStop(bench :: BasePart)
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
