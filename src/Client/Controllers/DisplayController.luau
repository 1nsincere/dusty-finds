-- DisplayController.luau
-- Purpose: shelves and pedestals on the client. (1) Draws the item on every plot's occupied slot for everyone,
-- from the slot part's attributes (ItemId, Golden, Stars) that DisplayService sets on the server.
-- (2) In MY shop, adds a prompt to each unlocked slot: "Place item" (opens the Inventory picker) or "Take back"
-- (RequestRemoveFromSlot). The server checks everything (ownership, distance, state, slot free/unlocked).
-- Owner: Dev 3 (Sean). Depends on: InventoryController (OpenPicker), UiTheme, Shared.Remotes,
-- Shared.Config.Items, Workspace.Plots (DisplaySlots/Slot<N>, ExhibitSlots/Exhibit<N>, attributes SlotIndex,
-- Enabled, ItemId, Golden, Stars; OwnerUserId on the plot), ReplicatedStorage.Assets.Items (real models, later).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local ItemVfx = require(script.Parent.Parent:WaitForChild("ItemVfx")) -- ambient glow by rarity (Config.ItemVfx)
local RunService = game:GetService("RunService")
local Mutations = require(Shared:WaitForChild("Config"):WaitForChild("Mutations")) -- the name prefix of a mutated item
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local RunService = game:GetService("RunService")

local DisplayController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local PLACEHOLDER_SIZE = Vector3.new(1.2, 1.2, 1.2) -- until Dev 2's item models exist
local TAG_MAX_DISTANCE = 30 -- name tags only show when close, to keep the street readable
local TAG_WIDTH_STUDS = 2.15 -- slots are 2.5 studs apart: leaves a visible gap between neighbouring tags
local TAG_BACKGROUND = Color3.fromRGB(31, 45, 58) -- UI ink colour (same as window text)
local REMOVE_COOLDOWN = 1.5
-- Folder name in the plot -> the `kind` the server expects, and the words players see.
local KINDS = {
	DisplaySlots = { kind = "Display", label = "Shelf" },
	ExhibitSlots = { kind = "Exhibit", label = "Pedestal" },
}

local player = Players.LocalPlayer
local others = nil
local visualsFolder: Folder? = nil
local visuals: { [BasePart]: Instance } = {} -- [slot part] = the item drawn on it
local bases: { [BasePart]: CFrame } = {} -- [slot] = where its item sits when not floating (see Floating items below)
local floating: { [BasePart]: boolean } = {}
local removeCooldownUntil: { [BasePart]: number } = {}

local function log(...)
	if DEBUG then
		print("[DisplayController]", ...)
	end
end

local function starsText(stars: any): string
	local n = if type(stars) == "number" then math.clamp(math.floor(stars), 0, 3) else 0
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

-- ===== Visuals (every plot, everyone) =====

-- A real model from ReplicatedStorage.Assets.Items.<ItemId> if Dev 2 made one, else a rarity-colored block.
local function makeItemVisual(itemId: string, golden: boolean): (Instance, BasePart)
	local models = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Items")
	local template = models and models:FindFirstChild(itemId)
	if template and template:IsA("Model") then
		local model = template:Clone()
		-- Shelf items are restored: put each loose part in its socket, then drop the restoration helpers
		-- (dirt/rust decals, ghost sockets, tray decoys) so only the finished item shows.
		local sockets, loose = model:FindFirstChild("Sockets"), model:FindFirstChild("LooseParts")
		if sockets and loose then
			for _, piece in loose:GetChildren() do
				local socket = sockets:FindFirstChild(piece.Name)
				if socket and socket:IsA("BasePart") and piece:IsA("BasePart") then
					piece.CFrame = socket.CFrame
					piece.Parent = model
				end
			end
		end
		for _, helper in { "Sockets", "LooseParts", "DirtSpots", "RustSpots" } do
			local folder = model:FindFirstChild(helper)
			if folder then folder:Destroy() end
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false -- don't block clicks/prompts on the slot underneath
				part.CanTouch = false
			end
		end
		ItemVfx.Attach(model, itemId) -- Rare+ items shimmer; Legendary and up glow (nothing with Reduce effects)
		local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		return model, primary :: BasePart
	end
	local def = Items[itemId]
	local block = Instance.new("Part")
	block.Size = PLACEHOLDER_SIZE
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.Material = if golden then Enum.Material.Neon else Enum.Material.SmoothPlastic
	block.Color = if golden then UiTheme.Golden else UiTheme.rarityColor(def and def.rarity)
	return block, block
end

local function clearVisual(slot: BasePart)
	local old = visuals[slot]
	if old then
		old:Destroy()
		visuals[slot] = nil
		bases[slot] = nil
		floating[slot] = nil
	end
end

-- ===== Floating items (skins with look.floatItems, e.g. Sakura Starlight) =====
-- On a shelf or pedestal whose skin has look.floatItems, the item lifts off its pad and hovers: a slow bob and a gentle sway. It is
-- only how the item is DRAWN on this screen (the real slot, price and selling are unchanged). Off with Reduce effects.
local FLOAT_LIFT = 0.6 -- studs above the pad
local FLOAT_BOB = 0.16
local plotFloats: { [Instance]: { at: number, Display: boolean, Exhibit: boolean } } = {}

local function plotOfSlot(slot: Instance): Instance?
	local plots = workspace:FindFirstChild("Plots")
	local node: Instance? = slot.Parent
	while node and node.Parent ~= plots do
		node = node.Parent
	end
	return node
end

-- Does this plot's shelf / pedestal skin float its items? Rescanned every 2 s (skins change rarely).
local function floatsOn(slot: BasePart): boolean
	local plot = plotOfSlot(slot)
	if plot == nil or slot.Parent == nil then
		return false
	end
	local entry = plotFloats[plot]
	local now = os.clock()
	if entry == nil or now - entry.at > 2 then
		entry = { at = now, Display = false, Exhibit = false }
		for _, d in plot:GetDescendants() do
			local id = d:GetAttribute("Skin") or d:GetAttribute("SkinId")
			local skin = if type(id) == "string" then Skins.BY_ID[id] else nil
			if skin and skin.look.floatItems then
				if skin.kind == "Shelf" then
					entry.Display = true
				elseif skin.kind == "Pedestal" then
					entry.Exhibit = true
				end
			end
		end
		plotFloats[plot] = entry
	end
	return if slot.Parent.Name == "DisplaySlots" then entry.Display elseif slot.Parent.Name == "ExhibitSlots" then entry.Exhibit else false
end

local function animateFloaters(now: number)
	local reduce = ClientState.Get("settings.reduceEffects") == true
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local bodyPos = if body and body:IsA("BasePart") then body.Position else camPos -- near me or near my camera (both are fine)
	for slot, visual in visuals do
		local base = bases[slot]
		if base == nil or visual.Parent == nil then
			continue
		end
		local near = (slot.Position - camPos).Magnitude < 70 or (slot.Position - bodyPos).Magnitude < 70
		local on = not reduce and near and floatsOn(slot)
		if on then
			local seed = slot.Position.X * 0.7 + slot.Position.Z * 1.3
			local lift = FLOAT_LIFT + FLOAT_BOB * math.sin(now * 1.15 + seed)
			visual:PivotTo(base * CFrame.new(0, lift, 0) * CFrame.Angles(0, 0.22 * math.sin(now * 0.55 + seed), 0))
			floating[slot] = true
		elseif floating[slot] then
			visual:PivotTo(base) -- back on the pad
			floating[slot] = nil
		end
	end
end

local function renderSlot(slot: BasePart)
	clearVisual(slot)
	local itemId = slot:GetAttribute("ItemId")
	if type(itemId) ~= "string" or visualsFolder == nil then
		return
	end
	local golden = slot:GetAttribute("Golden") == true
	local visual, anchorPart = makeItemVisual(itemId, golden)

	-- Sit on top of the slot part (shelf pad or pedestal top), facing the slot's front.
	-- Models are measured as a whole (bounding box), so the LOWEST part touches the pad
	-- even if the pivot isn't at the bottom (Item Model Contract: pivot at Base's centre).
	local slotTop = slot.CFrame * CFrame.new(0, slot.Size.Y / 2, 0)
	-- Shelf pads all face the plot's front, but shelves run along the side walls, so a shaped item would stand
	-- sideways to the customer. Turn shelf items to face out of their shelf, toward the middle of the shop floor.
	if slot.Parent and slot.Parent.Name == "DisplaySlots" then
		local floor: Instance? = nil
		local node: Instance? = slot.Parent
		while node and not floor do
			floor = node:FindFirstChild("Floor")
			node = node.Parent
		end
		if floor and floor:IsA("BasePart") then
			local out = slot.CFrame.RightVector
			if out:Dot(floor.Position - slot.Position) < 0 then
				out = -out
			end
			slotTop = CFrame.lookAt(slotTop.Position, slotTop.Position + out, slot.CFrame.UpVector)
		end
	end
	local boxCFrame, boxSize
	if visual:IsA("Model") then
		visual:PivotTo(slotTop)
		boxCFrame, boxSize = visual:GetBoundingBox()
		local bottom = slotTop:PointToObjectSpace(boxCFrame.Position).Y - boxSize.Y / 2
		visual:PivotTo(slotTop * CFrame.new(0, -bottom, 0))
		boxCFrame, boxSize = visual:GetBoundingBox()
	else
		local block = visual :: BasePart
		block.CFrame = slotTop * CFrame.new(0, block.Size.Y / 2, 0)
		boxCFrame, boxSize = block.CFrame, block.Size
	end
	-- Name tag floats 1 stud above the top of the whole item, whatever its shape.
	local topY = boxCFrame.Position.Y + boxSize.Y / 2
	local tagOffsetY = topY - (anchorPart and anchorPart.Position.Y or boxCFrame.Position.Y) + 1

	-- Name tag: "Vintage Tin Robot ★★☆" (+ 🌟 for golden), seen by owner and visitors.
	local def = Items[itemId]
	local tag = Instance.new("BillboardGui")
	-- Sized in studs (under the 2.5-stud slot spacing) so tags shrink with distance and never overlap.
	tag.Size = UDim2.fromScale(TAG_WIDTH_STUDS, TAG_WIDTH_STUDS / 2.2) -- 2 lines: name, then stars
	tag.StudsOffsetWorldSpace = Vector3.new(0, tagOffsetY, 0) -- world up, even if the item is rotated
	tag.MaxDistance = TAG_MAX_DISTANCE
	tag.LightInfluence = 0 -- same look in the bright town and inside the shop
	tag.Parent = anchorPart or visual
	-- Dark rounded pill: white text alone vanished against the bright cream walls / sky (place v79 town), and a
	-- gap between pills keeps neighbouring tags from reading as one long line.
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = TAG_BACKGROUND
	label.BackgroundTransparency = 0.2
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.06, 0)
	padding.PaddingRight = UDim.new(0.06, 0)
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.Parent = label
	-- a Don Kritiko mutation shows as its icon + name prefix ("✨ Gleaming Tin Robot", Config/Mutations)
	local mutation = Mutations.BY_ID[slot:GetAttribute("Mutation") or ""]
	local shownName = Mutations.Name(slot:GetAttribute("Mutation"), def and def.name or itemId)
	label.Text = `{if mutation then mutation.icon .. " " elseif golden then "🌟 " else ""}{shownName}\n{starsText(slot:GetAttribute("Stars"))}`
	label.Parent = tag

	visual.Name = "Item_" .. slot.Name
	visual.Parent = visualsFolder
	visuals[slot] = visual
	bases[slot] = visual:GetPivot()
	floating[slot] = nil
end

-- ===== Prompts (my plot only) =====

local function isMine(plot: Instance): boolean
	return plot:GetAttribute("OwnerUserId") == player.UserId
end

local function updatePrompt(slot: BasePart, prompt: ProximityPrompt, plot: Instance, info)
	local index = slot:GetAttribute("SlotIndex")
	local occupied = type(slot:GetAttribute("ItemId")) == "string"
	prompt.ObjectText = `{info.label} {index or "?"}`
	prompt.ActionText = if occupied then "Take back" else "Place item"
	-- Only in my shop, only unlocked slots (Enabled is set by PlotService from my upgrades).
	prompt.Enabled = isMine(plot)
		and slot:GetAttribute("Enabled") == true
		and type(index) == "number"
		and os.clock() >= (removeCooldownUntil[slot] or 0)
end

local function hookSlot(slot: BasePart, plot: Instance, info)
	renderSlot(slot)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SlotPrompt"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = slot
	local function refresh()
		updatePrompt(slot, prompt, plot, info)
	end
	refresh()

	prompt.Triggered:Connect(function()
		local index = slot:GetAttribute("SlotIndex")
		if not isMine(plot) or type(index) ~= "number" then
			return
		end
		if type(slot:GetAttribute("ItemId")) == "string" then
			-- Take back: the server returns it to my inventory (refused if a customer reserved it or I'm full).
			removeCooldownUntil[slot] = os.clock() + REMOVE_COOLDOWN
			refresh()
			Remotes.RequestRemoveFromSlot:FireServer(info.kind, index)
			log("asked to take back", info.kind, index)
			task.delay(REMOVE_COOLDOWN, refresh)
		else
			local inventory = others and others.InventoryController
			if inventory and inventory.OpenPicker then
				inventory.OpenPicker(info.kind, index, `{info.label} {index}`)
			end
		end
	end)

	for _, attribute in { "ItemId", "Golden", "Stars", "Mutation" } do
		slot:GetAttributeChangedSignal(attribute):Connect(function()
			renderSlot(slot)
			refresh()
		end)
	end
	slot:GetAttributeChangedSignal("Enabled"):Connect(refresh)
	-- a pedestal can move (Exhibit1 goes upstairs with the Showroom, PlotService MoveWithExpansion): redraw its item there
	slot:GetPropertyChangedSignal("CFrame"):Connect(function()
		renderSlot(slot)
	end)
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
end

-- Streaming-safe: a slot part can arrive after we start (player spawned away from the shop) and is a NEW instance each
-- time it streams back in (its prompt/visual went with the old one). So hook every slot whenever it appears, and drop
-- our bookkeeping when it leaves.
local hooked: { [BasePart]: boolean } = {}

local function tryHookSlot(slot: Instance, plot: Instance)
	if not slot:IsA("BasePart") or hooked[slot] then
		return
	end
	local folder = slot.Parent
	local info = folder and KINDS[folder.Name]
	if not info then
		return
	end
	hooked[slot] = true
	hookSlot(slot, plot, info)
	slot.AncestryChanged:Connect(function(_, parent)
		if parent == nil or not slot:IsDescendantOf(workspace) then
			hooked[slot] = nil
			clearVisual(slot)
			removeCooldownUntil[slot] = nil
		end
	end)
end

local function hookPlot(plot: Instance)
	for _, inst in plot:GetDescendants() do
		tryHookSlot(inst, plot)
	end
	plot.DescendantAdded:Connect(function(inst)
		tryHookSlot(inst, plot)
	end)
end

-- ===== Lifecycle =====

function DisplayController.Init(otherControllers)
	others = otherControllers
	log("Init")
end

function DisplayController.Start()
	log("Start")
	task.spawn(function()
		local plots = workspace:WaitForChild("Plots", 10)
		if plots == nil then
			warn("[DisplayController] Workspace.Plots not found")
			return
		end
		visualsFolder = Instance.new("Folder")
		visualsFolder.Name = "ShelfItems" -- client-side drawings; the truth is the server's slot attributes
		visualsFolder.Parent = workspace
		for _, plot in plots:GetChildren() do
			hookPlot(plot)
		end
		plots.ChildAdded:Connect(hookPlot) -- a plot model that streams in later
		RunService.Heartbeat:Connect(function()
			animateFloaters(os.clock())
		end)
		log(`ready: {#plots:GetChildren()} plots hooked (slots hook as they stream in)`)
	end)
end

return DisplayController
