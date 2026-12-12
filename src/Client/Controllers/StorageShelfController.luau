-- StorageShelfController.luau (StarterPlayerScripts.Client.Controllers.StorageShelfController)
-- Purpose: draws the items on every shop's storage room shelves (StorageShelves/Slot1..16), for owners AND visitors.
-- The server (StorageShelfService) decides what goes where through slot attributes (ItemId, Golden) and the folder's
-- More / MoreReady attributes; this only draws. Items look as they really are: on the "To restore" half still dirty and rusty,
-- missing parts still missing; on the "Ready to sell" half (slot attribute Ready) clean and complete. Each half has a sign
-- ("TO RESTORE", "READY TO SELL", with "+N more" when the shelf is full). MakeItem is also used by StaffNpcs (what they carry).
-- Purely visual: no prompts, no remotes.
-- Owner: Dev 3 (Sean). Depends on: Workspace.Plots.PlotN.{StorageShelves, StorageRoom.MoreSign}, ReplicatedStorage.Assets.Items
-- (Item Model Contract: Base + DirtSpots/RustSpots/Sockets/LooseParts), Shared.Config.Items, UiTheme (rarity colours).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Items"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local StorageShelfController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local MAX_HEIGHT = 2.1 -- studs between a shelf board and the one above it (upper tier is the tightest)
local MAX_FOOTPRINT = 2.0 -- slots are 2.35 apart: keep items from touching their neighbours
local PLACEHOLDER_SIZE = Vector3.new(1.4, 1.2, 1.4)

local visuals: { [BasePart]: Instance } = {}
local folder: Folder? = nil

local function log(...)
	if DEBUG then
		print("[StorageShelfController]", ...)
	end
end

-- The real item model if there is one, else a small rarity-coloured crate. clean = false: as found (dirt, rust, missing parts);
-- clean = true: restored (loose parts in their sockets, no dirt or rust; same as DisplayController's shelf items).
local function makeVisual(itemId: string, golden: boolean, clean: boolean): Instance
	local models = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Items")
	local template = models and models:FindFirstChild(itemId)
	if template and template:IsA("Model") then
		local model = template:Clone()
		local sockets, loose = model:FindFirstChild("Sockets"), model:FindFirstChild("LooseParts")
		if clean and sockets and loose then
			for _, piece in loose:GetChildren() do
				local socket = sockets:FindFirstChild(piece.Name)
				if socket and socket:IsA("BasePart") and piece:IsA("BasePart") then
					piece.CFrame = socket.CFrame
					piece.Parent = model
				end
			end
		end
		for _, helper in if clean then { "Sockets", "LooseParts", "DirtSpots", "RustSpots" } else { "Sockets", "LooseParts" } do -- restoration-only
			local f = model:FindFirstChild(helper)
			if f then
				f:Destroy()
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		return model
	end
	local def = Items[itemId]
	local block = Instance.new("Part")
	block.Size = PLACEHOLDER_SIZE
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.CanTouch = false
	block.Material = Enum.Material.WoodPlanks
	block.Color = if golden then UiTheme.Golden else UiTheme.rarityColor(def and def.rarity)
	return block
end

-- An item small enough to hold or put on a bench (not parented). Used by StaffNpcs.
function StorageShelfController.MakeItem(itemId: string, golden: boolean, clean: boolean): Model
	local visual = makeVisual(itemId, golden, clean)
	local model: Model
	if visual:IsA("Model") then
		model = visual
	else
		model = Instance.new("Model")
		visual.Parent = model
	end
	local _, size = model:GetBoundingBox()
	local fit = math.min(1, 1.7 / math.max(size.X, size.Y, size.Z, 0.01))
	if fit < 0.999 then
		model:ScaleTo(model:GetScale() * fit)
	end
	-- pivot = the middle of the bottom, so it stands where it is put
	local box, boxSize = model:GetBoundingBox()
	model.PrimaryPart = nil
	model.WorldPivot = box * CFrame.new(0, -boxSize.Y / 2, 0)
	return model
end

local function clear(slot: BasePart)
	local old = visuals[slot]
	if old then
		old:Destroy()
		visuals[slot] = nil
	end
end

local function render(slot: BasePart)
	clear(slot)
	local itemId = slot:GetAttribute("ItemId")
	if type(itemId) ~= "string" or folder == nil then
		return
	end
	local visual = makeVisual(itemId, slot:GetAttribute("Golden") == true, slot:GetAttribute("Ready") == true)
	-- stand on the slot, facing the room (the slot part looks into the room)
	local top = slot.CFrame * CFrame.new(0, slot.Size.Y / 2, 0)
	if visual:IsA("Model") then
		visual:PivotTo(top)
		local _, size = visual:GetBoundingBox()
		local fit = math.min(1, MAX_HEIGHT / math.max(size.Y, 0.01), MAX_FOOTPRINT / math.max(size.X, size.Z, 0.01))
		if fit < 0.999 then
			visual:ScaleTo(visual:GetScale() * fit)
		end
		local box, boxSize = visual:GetBoundingBox()
		local bottom = top:PointToObjectSpace(box.Position).Y - boxSize.Y / 2
		visual:PivotTo(top * CFrame.new(0, -bottom, 0))
	else
		local block = visual :: BasePart
		block.CFrame = top * CFrame.new(0, block.Size.Y / 2, 0)
	end
	visual.Name = "Stored_" .. slot.Name
	visual.Parent = folder
	visuals[slot] = visual
end

-- The two shelf signs. StorageRoom.MoreSign stands on the side shelf ("To restore"); the "Ready to sell" one is a copy made here,
-- on top of the front shelf, facing the room.
local readySigns: { [Instance]: BasePart } = {}

local function writeSign(sign: BasePart?, title: string, more: any)
	local label = sign and sign:FindFirstChild("More", true)
	if sign and label and label:IsA("TextLabel") then
		sign.Transparency = 0
		label.TextScaled = true
		label.Text = if type(more) == "number" and more > 0 then `{title} (+{more} more)` else title
	end
end

local function updateSigns(plot: Instance, shelves: Instance)
	local room = plot:FindFirstChild("StorageRoom")
	local sign = room and room:FindFirstChild("MoreSign")
	if not (room and sign and sign:IsA("BasePart")) then
		return
	end
	writeSign(sign, "TO RESTORE", shelves:GetAttribute("More"))
	local top = room:FindFirstChild("ShelfFront_Board4")
	local ready = readySigns[plot]
	if ready == nil and top and top:IsA("BasePart") then
		local copy = sign:Clone()
		copy.Name = "ReadySign"
		-- the two shelves face each other, so this sign looks the opposite way
		local out = -sign.CFrame.LookVector
		local pos = top.Position + Vector3.new(0, top.Size.Y / 2 + copy.Size.Y / 2, 0) + out * 0.9
		copy.CFrame = CFrame.lookAt(pos, pos + out)
		copy.Parent = folder
		readySigns[plot] = copy
		ready = copy
	end
	writeSign(ready, "READY TO SELL", shelves:GetAttribute("MoreReady"))
end

local function hookSlot(slot: Instance)
	if not slot:IsA("BasePart") or slot:GetAttribute("SlotIndex") == nil then
		return
	end
	slot:GetAttributeChangedSignal("ItemId"):Connect(function()
		render(slot)
	end)
	slot:GetAttributeChangedSignal("Golden"):Connect(function()
		render(slot)
	end)
	slot:GetAttributeChangedSignal("Ready"):Connect(function()
		render(slot)
	end)
	slot.AncestryChanged:Connect(function()
		if slot.Parent == nil then
			clear(slot)
		end
	end)
	render(slot)
end

local function hookPlot(plot: Instance)
	task.spawn(function()
		local shelves = plot:WaitForChild("StorageShelves", 30)
		if shelves == nil then
			return -- an older plot without a storage room: nothing to draw
		end
		shelves.ChildAdded:Connect(hookSlot) -- slots stream in one by one
		for _, slot in shelves:GetChildren() do
			hookSlot(slot)
		end
		local function refresh()
			updateSigns(plot, shelves)
		end
		shelves:GetAttributeChangedSignal("More"):Connect(refresh)
		shelves:GetAttributeChangedSignal("MoreReady"):Connect(refresh)
		local room = plot:WaitForChild("StorageRoom", 30) -- the sign and the shelf board can stream in later than the slots
		if room then
			room.ChildAdded:Connect(function(child)
				if child.Name == "MoreSign" then
					child:WaitForChild("SurfaceGui", 10)
					refresh()
				elseif child.Name == "ShelfFront_Board4" then
					refresh()
				end
			end)
		end
		refresh()
	end)
end

function StorageShelfController.Init(_others) end

function StorageShelfController.Start()
	folder = Instance.new("Folder")
	folder.Name = "StorageShelfItems"
	folder.Parent = workspace
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
		local plots = workspace:WaitForChild("Plots", 30)
		while plots == nil do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 30)
		end
		plots.ChildAdded:Connect(hookPlot)
		for _, plot in plots:GetChildren() do
			hookPlot(plot)
		end
		log("ready")
	end)
end

return StorageShelfController
