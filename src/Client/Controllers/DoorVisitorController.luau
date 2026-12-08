-- DoorVisitorController.luau (StarterPlayerScripts.Client.Controllers.DoorVisitorController)
-- Purpose: the carolers at a shop door (docs/21 section 3.3), seen by everyone nearby, and the owner's choice card.
-- The server (DoorVisitorService) only sets Workspace attributes: CarolersOut (plot name), CarolersVisit (id), CarolersOwner
-- (user id), CarolersAnswer (choice). Here the three kids walk up from the street, stand in a little arc at the door and sing
-- (bubbles), cheer when the owner answers, then walk away. Bodies are only built when the camera is within VIEW_RANGE of the door.
-- The owner's card offers: a little pamasko, a bigger one, a dusty Common / Uncommon find, or "Pasensya na po" (no penalty).
-- Amounts here are only for display: the server works out the real amount and the item (RequestDoorVisitorChoice).
-- Owner: Dev 2 (Dwayne) / Sean (card), built by Claude 2026-12-08. Depends on: NpcKit, Config.Bayanihan / Items, ClientState,
-- Remotes.RequestDoorVisitorChoice, Workspace.Plots.<plot>.CustomerPath.Door + Approach.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Bayanihan = require(Config:WaitForChild("Bayanihan"))
local Items = require(Config:WaitForChild("Items"))
local Remotes = require(ReplicatedStorage.Shared:WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow"))
local allControllers: any = nil
local cardWanted = false -- the card should be up, but waits while a window (Skins Stall, Inventory...) is open
local cardShown = false

local DoorVisitorController = {}
local DEBUG = RunService:IsStudio()
local LocalPlayer = Players.LocalPlayer

local VIEW_RANGE = 160 -- studs from the door: closer than this the kids are drawn
local WALK_IN = 24 -- studs: they come from this far out on the street
local EXTRA_LOOKS = { "Kid", "Student" }
local CAROL = {
	carol = { "Sa may bahay, ang aming bati!", "Merry Christmas na maluwalhati!", "Ang pasko ay sumapit!", "Fa la la la la!" },
	thanks = { "Salamat po!", "Thank you, thank you!", "Ang babait ninyo!", "Maligayang Pasko po!" },
	decline = { "Okay lang po!", "Merry Christmas pa rin po!", "Babalik po kami!" },
}

local WALNUT = UiTheme.Cream
local CREAM = UiTheme.Ink
local GOLD = UiTheme.Golden

local function log(...)
	if DEBUG then
		print("[DoorVisitorController]", ...)
	end
end

-- ===== the kids =====
type Kid = { body: NpcKit.Body, from: Vector3, spot: Vector3, face: Vector3 }
local kids: { Kid } = {}
local folder: Folder? = nil
local door: { pos: Vector3, out: Vector3 }? = nil
local phase = "none" -- none / coming / singing / leaving
local phaseAt = 0
local heartbeat: RBXScriptConnection? = nil

local function doorOf(plotName: string): { pos: Vector3, out: Vector3 }?
	local plots = Workspace:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(plotName)
	local path = plot and plot:FindFirstChild("CustomerPath")
	local d = path and path:FindFirstChild("Door")
	local a = path and path:FindFirstChild("Approach")
	if not (d and a and d:IsA("BasePart") and a:IsA("BasePart")) then
		return nil
	end
	local out = (a.Position - d.Position) * Vector3.new(1, 0, 1)
	if out.Magnitude < 0.01 then
		return nil
	end
	-- stand on whatever is under the door (the step or the pavement)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character or Instance.new("Folder") }
	local base = d.Position + out.Unit * 4
	local hit = Workspace:Raycast(base + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), params)
	local ground = if hit then hit.Position.Y else d.Position.Y - d.Size.Y / 2
	return { pos = Vector3.new(d.Position.X, ground, d.Position.Z), out = out.Unit }
end

local function clearKids()
	for _, k in kids do
		k.body.model:Destroy()
	end
	table.clear(kids)
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
end

local function at(k: Kid, pos: Vector3, look: Vector3)
	local p = pos + Vector3.new(0, k.body.rootOffset, 0)
	k.body.model:PivotTo(CFrame.lookAt(p, p + Vector3.new(look.X, 0, look.Z).Unit))
end

local function step()
	local d = door
	if d == nil or #kids == 0 then
		return
	end
	local now = os.clock()
	local t = now - phaseAt
	local answer = Workspace:GetAttribute("CarolersAnswer")
	for i, k in kids do
		local walkTime = (k.from - k.spot).Magnitude / k.body.person.walk
		if phase == "coming" then
			local f = math.clamp((t - (i - 1) * 0.35) / walkTime, 0, 1)
			if f < 1 then
				at(k, k.from:Lerp(k.spot, f), k.spot - k.from)
				NpcKit.Play(k.body, if f > 0 then "walk" else "idle")
			else
				at(k, k.spot, k.face)
				NpcKit.Play(k.body, "idle")
			end
		elseif phase == "leaving" then
			local f = math.clamp((t - (i - 1) * 0.25) / walkTime, 0, 1)
			at(k, k.spot:Lerp(k.from, f), k.from - k.spot)
			NpcKit.Play(k.body, if f < 1 then "walk" else "idle")
			NpcKit.SetBubble(k.body, nil)
			NpcKit.SetTag(k.body, false)
		end
		if phase ~= "leaving" then
			-- one kid sings at a time; after the answer they all thank you together
			local beat = math.floor(now / Bayanihan.SingEvery)
			local talking = (now % Bayanihan.SingEvery) < Bayanihan.SingEvery * 0.8
			local text = nil
			if answer ~= nil then
				-- quicker turns for the thank-you, still one bubble at a time so they never overlap
				local turn = math.floor(now / 1.6)
				local pool = if answer == "Decline" then "decline" else "thanks"
				text = if turn % #kids == i - 1 then NpcKit.LineFor(nil, pool, turn, nil, CAROL) else nil
				if beat % 2 == i % 2 then
					NpcKit.Emote(k.body, if answer == "Decline" then "wave" else "cheer")
				end
			elseif t > 3 and talking and beat % #kids == i - 1 then
				text = NpcKit.LineFor(k.body.person, "carol", beat, nil, CAROL)
				if beat % 3 == 0 then
					NpcKit.Emote(k.body, "cheer")
				end
			end
			NpcKit.SetBubble(k.body, text)
			NpcKit.SetTag(k.body, true)
		end
	end
	if phase == "leaving" and t > 6 then
		phase = "none"
		clearKids()
		door = nil
	end
end

local function spawnKids(visitId: string)
	clearKids()
	local d = door :: { pos: Vector3, out: Vector3 }
	local side = d.out:Cross(Vector3.yAxis)
	local people = {}
	for _, id in Bayanihan.Kids do
		local p = NpcKit.CastPerson(id)
		if p then
			table.insert(people, p)
		end
	end
	local seed = 0
	for i = 1, #visitId do
		seed += string.byte(visitId, i) * i
	end
	local extra = NpcKit.ExtraPerson(Random.new(seed), EXTRA_LOOKS, nil)
	extra.scale = 0.85
	table.insert(people, 2, extra)
	for i, person in people do
		local offset = (i - (#people + 1) / 2) * 2.4
		local spot = d.pos + d.out * (5 + math.abs(offset) * 0.35) + side * offset
		local body = NpcKit.MakeBody(person)
		if body then
			body.model.Parent = folder
			local k = { body = body, from = spot + d.out * WALK_IN + side * offset * 0.5, spot = spot, face = -d.out }
			table.insert(kids, k)
			at(k, k.from, k.spot - k.from)
		end
	end
	heartbeat = RunService.Heartbeat:Connect(step)
end

-- ===== the owner's card =====
local card: Frame? = nil
local amounts: { TextButton } = {}
local itemButton: TextButton? = nil
local subtitle: TextLabel? = nil

local function giftCash(mult: number): number
	local level = ClientState.Get("level")
	return (Bayanihan.BaseCash + (if type(level) == "number" then level else 1) * Bayanihan.PerLevel) * mult
end

local function giveableItem(): string?
	local inventory = ClientState.Get("inventory")
	local best, bestValue = nil, math.huge
	for _, item in (if type(inventory) == "table" then inventory else {}) do
		local def = Items[item.itemId]
		if def and item.state == "Dirty" and not item.golden and Bayanihan.ItemRarities[def.rarity] and def.baseValue < bestValue then
			best, bestValue = def.name, def.baseValue
		end
	end
	return best
end

local function button(parent: Instance, text: string, color: Color3, order: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Choice" .. order
	b.LayoutOrder = order
	b.Size = UDim2.new(1, 0, 0, 40)
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.TextColor3 = Color3.fromRGB(40, 26, 14)
	b.Text = text
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.fromRGB(40, 26, 14)
	s.Thickness = 1.5
	s.Transparency = 0.3
	s.Parent = b
	b.Parent = parent
	return b
end

local function choose(choice: string)
	local visitId = Workspace:GetAttribute("CarolersVisit")
	if type(visitId) == "string" then
		Remotes.RequestDoorVisitorChoice:FireServer(visitId, choice)
	end
end

local function buildCard()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Carolers"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.IgnoreGuiInset = true
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, 400)
	frame.Size = UDim2.fromOffset(340, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = WALNUT
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Transparency = 0.15
	stroke.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 14), UDim.new(0, 14)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	pad.Parent = frame
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local function fit()
		local view = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X / 1000, view.Y / 640), 0.62, 1)
	end
	fit()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local head = Instance.new("TextLabel")
	head.LayoutOrder = 0
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 26)
	head.Font = Enum.Font.FredokaOne
	head.TextSize = 24
	head.TextColor3 = GOLD
	head.Text = "🎶 Carolers at your door!"
	head.Parent = frame
	local sub = Instance.new("TextLabel")
	sub.LayoutOrder = 1
	sub.BackgroundTransparency = 1
	sub.Size = UDim2.new(1, 0, 0, 34)
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 14
	sub.TextWrapped = true
	sub.TextColor3 = CREAM
	sub.Text = "Bunso and friends are singing for you. Give a little pamasko? Every gift grows the town's gift pile."
	sub.Parent = frame
	subtitle = sub

	local green = Color3.fromRGB(120, 210, 140)
	for i, tier in Bayanihan.Tiers do
		local b = button(frame, "", if i == 1 then green else GOLD, 1 + i)
		b.Activated:Connect(function()
			choose(tier.id)
		end)
		amounts[i] = b
	end
	local item = button(frame, "", Color3.fromRGB(150, 200, 235), 10)
	item.Activated:Connect(function()
		choose("Item")
	end)
	itemButton = item
	local no = button(frame, "Pasensya na po", UiTheme.Disabled, 11)
	no.TextColor3 = CREAM
	no.Activated:Connect(function()
		choose("Decline")
	end)
	card = frame
end

local function refreshCard()
	if card == nil then
		return
	end
	for i, tier in Bayanihan.Tiers do
		amounts[i].Text = `{tier.label}  ·  {UiTheme.formatCash(giftCash(tier.mult))}`
	end
	local name = giveableItem()
	local item = itemButton :: TextButton
	item.Text = if name then `Give a dusty find  ·  {name}` else "No dusty Common / Uncommon finds"
	item.Active = name ~= nil
	item.AutoButtonColor = name ~= nil
	item.BackgroundTransparency = if name then 0 else 0.55
end

local function showCard(on: boolean)
	local frame = card
	if frame == nil then
		return
	end
	cardWanted = on
	if on and OneWindow.AnyOpen(allControllers) then
		on = false -- try again when the window closes (the 1 s loop in Start)
	end
	if on == cardShown then
		return
	end
	cardShown = on
	if on then
		refreshCard()
		frame.Visible = true
		TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 1, -24) }):Play()
	else
		local tween = TweenService:Create(frame, TweenInfo.new(0.25), { Position = UDim2.new(0.5, 0, 1, 400) })
		tween.Completed:Connect(function()
			if Workspace:GetAttribute("CarolersOwner") ~= LocalPlayer.UserId or Workspace:GetAttribute("CarolersAnswer") ~= nil then
				frame.Visible = false
			end
		end)
		tween:Play()
	end
end

-- ===== attribute watching =====
local function cameraNear(pos: Vector3): boolean
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude <= VIEW_RANGE
end

local function onVisitChanged()
	local plotName = Workspace:GetAttribute("CarolersOut")
	local visitId = Workspace:GetAttribute("CarolersVisit")
	local mine = Workspace:GetAttribute("CarolersOwner") == LocalPlayer.UserId
	if type(plotName) == "string" and type(visitId) == "string" then
		door = doorOf(plotName)
		if door and cameraNear((door :: any).pos) then
			spawnKids(visitId)
			phase, phaseAt = "coming", os.clock()
		end
		showCard(mine and Workspace:GetAttribute("CarolersAnswer") == nil)
		log(`carolers at {plotName} (mine: {mine}, drawn: {#kids})`)
	else
		showCard(false)
		if #kids > 0 then
			phase, phaseAt = "leaving", os.clock()
		else
			door = nil
		end
	end
end

function DoorVisitorController.Init(controllers)
	allControllers = controllers
end

function DoorVisitorController.Start()
	folder = Instance.new("Folder")
	folder.Name = "Carolers"
	folder.Parent = Workspace
	task.spawn(function()
		if not NpcKit.LoadLooks() then
			warn("[DoorVisitorController] no looks: carolers are off")
			return
		end
		buildCard()
		Workspace:GetAttributeChangedSignal("CarolersOut"):Connect(onVisitChanged)
		Workspace:GetAttributeChangedSignal("CarolersAnswer"):Connect(function()
			if Workspace:GetAttribute("CarolersAnswer") ~= nil then
				showCard(false)
			end
		end)
		ClientState.OnChanged("inventory", function()
			if card and card.Visible then
				refreshCard()
			end
		end)
		onVisitChanged() -- a visit may already be on when we join
		-- someone who walks up while the kids are already singing sees them standing there
		task.spawn(function()
			while true do
				task.wait(1)
				-- a window opened over the card, or closed again: move the card out of the way / back
				if cardWanted ~= cardShown or (cardShown and OneWindow.AnyOpen(allControllers)) then
					showCard(cardWanted)
				end
				local visitId = Workspace:GetAttribute("CarolersVisit")
				local plotName = Workspace:GetAttribute("CarolersOut")
				if door == nil and type(plotName) == "string" then
					door = doorOf(plotName) -- the shop may have streamed in since
				end
				local d = door
				if #kids == 0 and phase ~= "leaving" and type(visitId) == "string" and d and cameraNear(d.pos) then
					spawnKids(visitId)
					phase, phaseAt = "coming", os.clock() - 60
				end
			end
		end)
		log("ready")
	end)
end

return DoorVisitorController
